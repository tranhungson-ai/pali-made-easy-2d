import admin from 'firebase-admin';
import { getFirestore, Firestore } from 'firebase-admin/firestore';

let firestoreInstance: Firestore | null = null;

export function getStore(): Firestore {
  if (!firestoreInstance) {
    if (admin.apps.length === 0) {
      admin.initializeApp({
        projectId: process.env.GCP_PROJECT_ID,
      });
    }
    firestoreInstance = getFirestore();
  }
  return firestoreInstance;
}

export interface PlayerRecord {
  uid: string;
  updated_at: string;
  punna_total: number;
  lessons_completed: number;
  [key: string]: unknown;
}

export async function upsertSave(
  uid: string,
  payload: Record<string, unknown>,
  email: string = '',
): Promise<{ uid: string; updated_at: string }> {
  const store = getStore();
  const now = new Date().toISOString();

  let punnaTotal = 0;
  if (typeof payload.punna_total === 'number') {
    punnaTotal = payload.punna_total;
  } else if (payload.punna && typeof payload.punna === 'object') {
    const p = payload.punna as Record<string, unknown>;
    if (typeof p.total === 'number') {
      punnaTotal = p.total;
    }
  }

  let lessonsCompleted = 0;
  if (typeof payload.lessons_completed === 'number') {
    lessonsCompleted = payload.lessons_completed;
  } else if (payload.completed_lessons && typeof payload.completed_lessons === 'object') {
    lessonsCompleted = Object.keys(payload.completed_lessons as object).length;
  }

  const record: PlayerRecord = {
    ...payload,
    uid,
    email,
    updated_at: now,
    punna_total: punnaTotal,
    lessons_completed: lessonsCompleted,
  };

  await store.collection('saves').doc(uid).set(record, { merge: true });
  return { uid, updated_at: now };
}

export async function getSave(uid: string): Promise<Record<string, unknown> | null> {
  const store = getStore();
  const doc = await store.collection('saves').doc(uid).get();
  if (!doc.exists) {
    return null;
  }
  return (doc.data() as Record<string, unknown>) ?? null;
}

export async function getLeaderboard(top: number = 20): Promise<Array<Record<string, unknown>>> {
  const store = getStore();
  const snapshot = await store.collection('saves').get();
  const players: Array<Record<string, unknown>> = [];

  snapshot.forEach((doc) => {
    const data = doc.data() as Record<string, unknown>;
    players.push({
      uid: doc.id,
      email: typeof data.email === 'string' ? data.email : '',
      punna_total: typeof data.punna_total === 'number' ? data.punna_total : 0,
      lessons_completed: typeof data.lessons_completed === 'number' ? data.lessons_completed : 0,
      updated_at: data.updated_at,
    });
  });

  players.sort((a, b) => {
    const punnaA = (a.punna_total as number) || 0;
    const punnaB = (b.punna_total as number) || 0;
    if (punnaB !== punnaA) {
      return punnaB - punnaA;
    }
    const lessonsA = (a.lessons_completed as number) || 0;
    const lessonsB = (b.lessons_completed as number) || 0;
    return lessonsB - lessonsA;
  });

  return players.slice(0, top);
}
