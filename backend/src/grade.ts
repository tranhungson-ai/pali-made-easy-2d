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

export async function gradeWithLLM(req: GradeRequest): Promise<GradeResult | null> {
  const apiKey = process.env.GRADE_LLM_API_KEY;
  if (!apiKey) {
    return null;
  }

  const apiBase = (process.env.GRADE_LLM_API_BASE || 'https://opencode.ai/zen/go/v1').replace(/\/+$/, '');
  const url = `${apiBase}/chat/completions`;

  const controller = new AbortController();
  const timeoutId = setTimeout(() => controller.abort(), 20000);

  try {
    const response = await fetch(url, {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
        Authorization: `Bearer ${apiKey}`,
      },
      body: JSON.stringify({
        model: 'deepseek-v4.1-flash',
        messages: [
          { role: 'system', content: SYSTEM_PROMPT },
          {
            role: 'user',
            content: `Đề bài: ${req.prompt}\nĐáp án chuẩn: ${JSON.stringify(req.expected)}\nCâu trả lời của học viên: ${req.given}`,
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
