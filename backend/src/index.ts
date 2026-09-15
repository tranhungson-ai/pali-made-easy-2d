import express from 'express';
import cors from 'cors';
import { router } from './routes.js';

const app = express();

const corsOrigin = process.env.CORS_ORIGIN;
if (corsOrigin) {
  app.use(
    cors({
      origin: (origin, callback) => {
        // Allow requests with no origin (e.g. server-to-server, curl, non-browser)
        if (!origin || origin === corsOrigin) {
          callback(null, true);
        } else {
          callback(new Error('Not allowed by CORS'));
        }
      },
      credentials: true,
    })
  );
} else {
  app.use(cors());
}

app.use(express.json());
app.use(router);

const port = process.env.PORT ? parseInt(process.env.PORT, 10) : 8080;
const server = app.listen(port, '0.0.0.0', () => {
  console.log(`Pali backend listening on port ${port}`);
});

export { app, server };
