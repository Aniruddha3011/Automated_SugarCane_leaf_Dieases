# Backend deployment

This service needs a persistent PostgreSQL database, a Clerk configuration for
the same Clerk instance as the Flutter app, and a host that supports a
container with the `resnet50_best.pth` checkpoint.

## 1. Configure environment variables

Create the deployment environment variables from `.env.example`:

```env
DATABASE_URL=postgresql+psycopg://DATABASE_USER:DATABASE_PASSWORD@DATABASE_HOST:5432/DATABASE_NAME
CLERK_ISSUER=https://YOUR_CLERK_INSTANCE.clerk.accounts.dev
```

`CLERK_ISSUER` must be the issuer for the Clerk publishable key used by the
Flutter client. If you use a live Clerk key in the mobile release, deploy the
backend with the corresponding live issuer. Do not configure a different
Clerk project on the server.

The API creates the `predictions` table at startup. The database user must be
allowed to create and alter that table on first deployment.

## 2. Build and run locally with Docker

From this directory:

```powershell
docker build -t canevision-api .
docker run --rm -p 8000:8000 --env-file .env canevision-api
```

Verify the startup completed and the selected model loaded:

```powershell
Invoke-RestMethod http://127.0.0.1:8000/health
```

The response must have `status: healthy` and `active_model: ResNet50`.

## 3. Deploy the container

Deploy the Docker image to a provider that supplies an HTTPS URL and supports
the image size and memory required by PyTorch/ResNet50. Configure the three
environment variables above in the provider dashboard; never commit `.env`.
Set the provider health check path to `/health` and route its assigned port to
the `PORT` environment variable (the image defaults to `8000`).

Use one application worker. The API preloads the model and each extra worker
loads a separate copy into memory.

## 4. Verify the deployed service

```powershell
Invoke-RestMethod https://YOUR_API_DOMAIN/health
```

Then sign in to the Flutter app, open **History**, choose the server URL
setting, and enter exactly:

```text
https://YOUR_API_DOMAIN
```

Upload a leaf image. A successful result requires a valid Clerk session token,
returns the prediction and Grad-CAM data, and writes a user-scoped history row
to PostgreSQL.

## Required API contract for Flutter

| Purpose | Request | Authentication |
| --- | --- | --- |
| Health check | `GET /health` | None |
| Predict | `POST /predict?explain=true`, multipart field `file` | `Authorization: Bearer <Clerk JWT>` |
| History | `GET /predictions?limit=50` | `Authorization: Bearer <Clerk JWT>` |

The Flutter client already implements this contract. Its server URL setting is
in-memory, so it must be entered again after an app restart until the mobile
app is updated to persist or compile in the deployed URL.
