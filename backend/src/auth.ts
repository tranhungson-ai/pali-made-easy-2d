import { Request, Response, NextFunction } from 'express';
import { createRemoteJWKSet, jwtVerify } from 'jose';

const GOOGLE_JWKS_URL = new URL('https://www.googleapis.com/oauth2/v3/certs');
const jwks = createRemoteJWKSet(GOOGLE_JWKS_URL);

export interface AuthenticatedUser {
  uid: string;
  email?: string;
  name?: string;
}

export interface AuthRequest extends Request {
  user?: AuthenticatedUser;
}

export async function verifyGoogleIdToken(token: string): Promise<AuthenticatedUser | null> {
  try {
    const audience = process.env.GOOGLE_CLIENT_ID;
    const { payload } = await jwtVerify(token, jwks, {
      issuer: 'https://accounts.google.com',
      audience: audience ? audience : undefined,
    });

    if (!payload.sub) {
      return null;
    }

    return {
      uid: payload.sub,
      email: typeof payload.email === 'string' ? payload.email : undefined,
      name: typeof payload.name === 'string' ? payload.name : undefined,
    };
  } catch (error) {
    return null;
  }
}

export async function requireAuth(req: AuthRequest, res: Response, next: NextFunction): Promise<void> {
  const authHeader = req.headers.authorization;
  if (!authHeader || !authHeader.startsWith('Bearer ')) {
    res.status(401).json({ error: 'Unauthorized: missing or invalid Authorization header' });
    return;
  }

  const token = authHeader.substring('Bearer '.length).trim();
  if (!token) {
    res.status(401).json({ error: 'Unauthorized: empty bearer token' });
    return;
  }

  const user = await verifyGoogleIdToken(token);
  if (!user) {
    res.status(401).json({ error: 'Unauthorized: invalid ID token' });
    return;
  }

  req.user = user;
  next();
}
