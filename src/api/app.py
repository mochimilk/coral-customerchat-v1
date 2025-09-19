from dotenv import load_dotenv
import uvicorn
import os

from api.api_routes import router as backend_router
from api.history_routes import router as history_router
from fastapi import FastAPI
from fastapi.middleware.cors import CORSMiddleware
load_dotenv()


def create_app() -> FastAPI:

    app = FastAPI(title="Conversation Knowledge Mining Solution Accelerator", version="1.0.0")

    # Configure CORS
    origins = [
        "http://localhost:3000",
        "http://localhost:5173",  # Vite default port
        "http://127.0.0.1:5173",
        "http://localhost:8000",
    ]
    
    # Add Azure website origins if running in production
    azure_env = os.environ.get("AZURE_WEBSITE_NAME")
    if azure_env:
        # Allow the frontend app to access the API
        origins.append(f"https://{azure_env}-app.azurewebsites.net")
        # For debugging, also allow cross-API communication
        origins.append(f"https://{azure_env}-api.azurewebsites.net")
    else:
        # In development, allow any origin
        origins.append("*")
    
    app.add_middleware(
        CORSMiddleware,
        allow_origins=origins,
        allow_credentials=True,
        allow_methods=["*"],
        allow_headers=["*"],
    )

    # Include routers
    app.include_router(backend_router, prefix="/api", tags=["backend"])
    app.include_router(history_router, prefix="/api/history", tags=["history"])

    @app.get("/health")
    async def health_check():
        """Health check endpoint"""
        return {"status": "healthy"}

    return app


app = create_app()


if __name__ == "__main__":
    uvicorn.run("app:app", host="127.0.0.1", port=8000, reload=True)
