# Saudi Genome Platform - Hugging Face Space Deployment
# Single container: Nginx (port 7860) + FastAPI (port 8000) + Flutter Web

FROM fedora:42

WORKDIR /app

# Install system dependencies
RUN dnf -y update && \
    dnf install -y \
        curl \
        gcc \
        python3-devel \
        python3-pip \
        nginx \
    && dnf clean all \
    && rm -rf /var/cache/dnf

# Setup Python environment
COPY backend/requirements.txt .
RUN pip3 install --no-cache-dir --prefer-binary -r requirements.txt

# In Dockerfile, don't COPY large data directories
# Only copy code, not data

# Copy all backend code, but exclude large data directories
COPY backend/ ./backend/
# Then remove any unwanted large data if accidentally copied (optional)
RUN rm -rf backend/data backend/venv backend/__pycache__

# Download model files from Hugging Face dataset
RUN pip install huggingface_hub
RUN python -c "from huggingface_hub import hf_hub_download; \
    hf_hub_download(repo_id='hanyghazal/saudi-genome-models', filename='cox_model_os.pkl', local_dir='/backend/models', repo_type='dataset'); \
    hf_hub_download(repo_id='hanyghazal/saudi-genome-models', filename='cox_model_production.pkl', local_dir='/backend/models', repo_type='dataset'); \
    hf_hub_download(repo_id='hanyghazal/saudi-genome-models', filename='cox_model_v2.0.pkl', local_dir='/backend/models', repo_type='dataset'); \
    hf_hub_download(repo_id='hanyghazal/saudi-genome-models', filename='multitask_survival_model.pt', local_dir='/backend/models', repo_type='dataset'); \
    hf_hub_download(repo_id='hanyghazal/saudi-genome-models', filename='training_lp_distribution.npy', local_dir='/backend/models', repo_type='dataset')"

# DON'T COPY backend/data/
# Copy pre-built Flutter web app (build locally first)
COPY frontend/build/web/ ./static/

# Copy nginx config and startup script
COPY hf/nginx.conf /etc/nginx/nginx.conf
COPY hf/start.sh /app/start.sh
RUN chmod +x /app/start.sh

# Environment setup
ENV PYTHONPATH=/app
ENV PORT=7860

# Health check via nginx -> FastAPI proxy
HEALTHCHECK --interval=30s --timeout=10s --retries=3 --start-period=40s \
    CMD curl -f http://localhost:7860/health || exit 1

EXPOSE 7860

CMD ["/app/start.sh"]