# Proyecto Telemedicina (Monorepo)

Monorepo unificado del sistema de telemedicina multi-tenant, integrado por el backend en FastAPI, el portal web en Angular y la aplicación móvil en Flutter.

## Estructura del monorepo

```text
Proyecto_Repe/
├── backend/    # API REST FastAPI, SQLAlchemy, Alembic y scripts de seed
├── frontend/   # Aplicación web Angular 21
├── mobile/     # Aplicación móvil Flutter (Android / iOS)
├── .gitignore
└── README.md
```

## Variables de entorno clave (`backend/.env`)

Copia `backend/.env.example` a `backend/.env` y configura al menos:

- **Base de datos PostgreSQL**: `DATABASE_URL` o `DB_HOST`, `DB_PORT`, `DB_NAME`, `DB_USER`, `DB_PASSWORD`, `DB_SSLMODE`
- **JWT y seguridad**: `JWT_SECRET_KEY`, `JWT_REFRESH_SECRET_KEY`, `JWT_RESET_SECRET_KEY`
- **CORS**: `CORS_ORIGINS` (ej. `http://localhost:4200`)
- **IA / Triage y reportes**:
  - `GEMINI_API_KEY` (clave API de Google Gemini para asistencia/triage IA)
  - `GROQ_API_KEY` (opcional, interpretación de reportes/transcripción)
- **Almacenamiento**: `STORAGE_BACKEND=local`, `STORAGE_LOCAL_DIR=storage_documents`, `STORAGE_PUBLIC_BASE_URL=http://localhost:8000`

> Nota móvil: si usas Firebase Push en `mobile/`, coloca tu archivo local `mobile/android/app/google-services.json` (ignorado por Git).

## Arranque local

### 1. Backend (FastAPI)

```powershell
cd backend
python -m venv .venv
.venv\Scripts\Activate.ps1
pip install -r requirements.txt
alembic upgrade head
uvicorn app.main:app --reload --host 0.0.0.0 --port 8000
```

Semilla demo opcional:

```powershell
python -m scripts.seed_demo_data
```

### 2. Frontend (Angular)

```powershell
cd frontend
npm install
npm start
```

Disponible por defecto en `http://localhost:4200`.

### 3. Mobile (Flutter + Android físico por USB)

Para que el dispositivo Android conectado por USB alcance el backend local en `localhost:8000`:

```powershell
adb reverse tcp:8000 tcp:8000
```

Luego ejecuta la app móvil:

```powershell
cd mobile
flutter pub get
flutter run
```
