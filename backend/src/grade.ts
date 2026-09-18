import crypto from 'node:crypto';

export interface GradeRequest {
  prompt: string;
  expected: string[];
  given: string;
}

export interface GradeResult {
  verdict: 'correct' | 'almost' | 'wrong';
  accuracy: number;
  feedback: string;
}

const SYSTEM_PROMPT =
  'Bạn là giáo viên Pali cho người Việt học Pali. So câu trả lời của học viên với đáp án chuẩn (một câu Pali hoặc nghĩa tiếng Việt). Ghi nhận biến thể đại từ (ông ấy/anh ấy/cô ấy/nó, tôi/mình) và cách diễn đạt tương đương. Chỉ trả JSON {"verdict":"correct|almost|wrong","accuracy":0-1,"feedback":"..."}.';

export function extractJson(text: string): Record<string, unknown> | null {
  const cleaned = text.replace(/<think>[\s\S]*?<\/think>/gi, '').trim();
  const match = cleaned.match(/\{[\s\S]*\}/);
  if (!match) return null;
  try {
    const parsed = JSON.parse(match[0]);
    if (parsed && typeof parsed === 'object' && !Array.isArray(parsed)) {
      return parsed as Record<string, unknown>;
    }
    return null;
  } catch {
    return null;
  }
}

export function parseGradeResponse(content: string): GradeResult | null {
  const parsed = extractJson(content);
  if (!parsed) {
    return null;
  }

  let rawAccuracy: number | undefined = undefined;
  if (typeof parsed.accuracy === 'number' && Number.isFinite(parsed.accuracy)) {
    rawAccuracy = parsed.accuracy;
  } else if (typeof parsed.accuracy === 'string') {
    const num = parseFloat(parsed.accuracy);
    if (Number.isFinite(num)) {
      rawAccuracy = num;
    }
  }

  let verdict: 'correct' | 'almost' | 'wrong';
  let accuracy: number;

  if (rawAccuracy !== undefined) {
    accuracy = Math.max(0, Math.min(1, rawAccuracy));
    if (accuracy >= 0.9) {
      verdict = 'correct';
    } else if (accuracy >= 0.5) {
      verdict = 'almost';
    } else {
      verdict = 'wrong';
    }
  } else {
    const v = typeof parsed.verdict === 'string' ? parsed.verdict.toLowerCase().trim() : '';
    if (v === 'correct') {
      verdict = 'correct';
      accuracy = 1.0;
    } else if (v === 'almost') {
      verdict = 'almost';
      accuracy = 0.7;
    } else {
      verdict = 'wrong';
      accuracy = 0.0;
    }
  }

  let feedback = typeof parsed.feedback === 'string' ? parsed.feedback.trim() : '';
  if (feedback.length > 200) {
    feedback = feedback.slice(0, 200);
  }

  return { verdict, accuracy, feedback };
}

// Calls one OpenAI-compatible provider and grades the answer. Returns null
// on any failure (caller falls back to the next provider or local grading).
async function callProvider(
  apiBase: string,
  apiKey: string,
  model: string,
  req: GradeRequest,
  extraHeaders?: Record<string, string>,
): Promise<GradeResult | null> {
  const url = `${apiBase}/chat/completions`;
  const controller = new AbortController();
  const timeoutId = setTimeout(() => controller.abort(), 20000);
  try {
    const response = await fetch(url, {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
        Authorization: `Bearer ${apiKey}`,
        ...extraHeaders,
      },
      body: JSON.stringify({
        model,
        messages: [
          { role: 'system', content: SYSTEM_PROMPT },
          {
            role: 'user',
            content: `Đề bài: ${req.prompt}
Đáp án chuẩn: ${JSON.stringify(req.expected)}
Câu trả lời của học viên: ${req.given}`,
          },
        ],
        temperature: 0.2,
        max_tokens: 1024,
      }),
      signal: controller.signal,
    });
    if (!response.ok) {
      return null;
    }
    const data = (await response.json()) as Record<string, unknown>;
    const choices = data.choices as Array<{ message?: { content?: string } }> | undefined;
    const content = choices?.[0]?.message?.content;
    if (!content || typeof content !== 'string') {
      return null;
    }
    return parseGradeResponse(content);
  } catch {
    return null;
  } finally {
    clearTimeout(timeoutId);
  }
}

// Failover chain: tier 1 = OpenRouter configured via GRADE_LLM_OR_* envs;
// tier 2 = deepseek-v4.1-flash (OpenCode GO);
// tier 3 = Qwen 3.8 flash (token-plan) configured via GRADE_LLM_FALLBACK_* envs.
// null from every provider = caller serves its local verdict (503 contract).
export async function gradeWithLLM(req: GradeRequest): Promise<GradeResult | null> {
  const orApiKey = process.env.GRADE_LLM_OR_API_KEY;
  if (orApiKey) {
    const orApiBase = (process.env.GRADE_LLM_OR_API_BASE || 'https://openrouter.ai/api/v1').replace(/\/+$/, '');
    const orModels = (process.env.GRADE_LLM_OR_MODELS || '')
      .split(',')
      .map((m) => m.trim())
      .filter(Boolean);
    for (const model of orModels) {
      const result = await callProvider(orApiBase, orApiKey, model, req);
      if (result) {
        console.log('[grade] served by openrouter', model);
        return result;
      }
    }
  }

  const apiKey = process.env.GRADE_LLM_API_KEY;
  if (apiKey) {
    const apiBase = (process.env.GRADE_LLM_API_BASE || 'https://opencode.ai/zen/go/v1').replace(/\/+$/, '');
    const model = process.env.GRADE_LLM_MODEL || 'deepseek-v4.1-flash';
    const result = await callProvider(apiBase, apiKey, model, req, {
      'x-opencode-session': crypto.randomUUID(),
    });
    if (result) {
      console.log('[grade] served by opencode', model);
      return result;
    }
  }

  const fallbackKey = process.env.GRADE_LLM_FALLBACK_API_KEY;
  if (fallbackKey) {
    const fallbackBase = (process.env.GRADE_LLM_FALLBACK_API_BASE || 'https://token-plan.ap-southeast-1.maas.aliyuncs.com/compatible-mode/v1').replace(/\/+$/, '');
    const fallbackModel = process.env.GRADE_LLM_FALLBACK_MODEL || 'qwen3.8-flash';
    const fallbackResult = await callProvider(fallbackBase, fallbackKey, fallbackModel, req);
    if (fallbackResult) {
      console.log('[grade] served by qwen', fallbackModel);
      return fallbackResult;
    }
  }

  console.log('[grade] all tiers failed');
  return null;
}
