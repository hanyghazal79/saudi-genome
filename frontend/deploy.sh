#!/bin/bash

# Saudi Genome Platform - Quick Start Deployment Script
# Automates full stack setup with Docker Compose

set -e  # Exit on error

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# ============================================================================
# CONFIGURATION
# ============================================================================

PROJECT_NAME="saudi-genome"
BACKEND_PORT=8000
FRONTEND_PORT=80
PGADMIN_PORT=5050
REDIS_PORT=6379
POSTGRES_PORT=5432

# ============================================================================
# HELPER FUNCTIONS
# ============================================================================

log_info() {
    echo -e "${BLUE}ℹ ${1}${NC}"
}

log_success() {
    echo -e "${GREEN}✓ ${1}${NC}"
}

log_warning() {
    echo -e "${YELLOW}⚠ ${1}${NC}"
}

log_error() {
    echo -e "${RED}✗ ${1}${NC}"
}

check_docker() {
    if ! command -v docker &> /dev/null; then
        log_error "Docker is not installed. Please install Docker first."
        exit 1
    fi
    
    if ! command -v docker-compose &> /dev/null; then
        log_error "Docker Compose is not installed. Please install Docker Compose first."
        exit 1
    fi
    
    log_success "Docker and Docker Compose found"
}

check_ports() {
    local ports=($BACKEND_PORT $FRONTEND_PORT $PGADMIN_PORT $REDIS_PORT $POSTGRES_PORT)
    
    for port in "${ports[@]}"; do
        if lsof -Pi :$port -sTCP:LISTEN -t >/dev/null 2>&1; then
            log_warning "Port $port is already in use. Make sure no other services are running."
        fi
    done
}

# ============================================================================
# MAIN DEPLOYMENT
# ============================================================================

main() {
    clear
    
    echo -e "${BLUE}"
    echo "╔════════════════════════════════════════════════════════════════╗"
    echo "║   Saudi Genome Platform - Quick Start Deployment               ║"
    echo "║   Multi-Omics Breast Cancer Risk Stratification System         ║"
    echo "╚════════════════════════════════════════════════════════════════╝"
    echo -e "${NC}"
    
    # Step 1: Prerequisites
    log_info "Step 1/6: Checking prerequisites..."
    check_docker
    check_ports
    log_success "All prerequisites met"
    
    # Step 2: Generate test data
    log_info "Step 2/6: Generating synthetic test data..."
    if [ -f "generate_test_data.py" ]; then
        python3 generate_test_data.py
        log_success "Test data generated in test_data/ directory"
    else
        log_warning "Test data script not found. Skipping test data generation."
    fi
    
    # Step 3: Environment setup
    log_info "Step 3/6: Setting up environment..."
    
    # Create .env file if it doesn't exist
    if [ ! -f ".env" ]; then
        cat > .env << 'EOF'
# Saudi Genome Configuration

# Backend
BACKEND_PORT=8000
DATABASE_URL=postgresql://admin:securepass123@saudi-genome-db:5432/saudi_genome
ENVIRONMENT=development
CORS_ORIGINS=*
API_LOG_LEVEL=INFO
MAX_FILE_SIZE_MB=50

# Frontend
FRONTEND_PORT=80
BACKEND_API_URL=http://localhost:8000

# PostgreSQL
POSTGRES_USER=admin
POSTGRES_PASSWORD=securepass123
POSTGRES_DB=saudi_genome

# pgAdmin
PGADMIN_EMAIL=admin@saudi-genome.local
PGADMIN_PASSWORD=admin_password

# Redis
REDIS_PORT=6379
EOF
        log_success "Created .env file"
    else
        log_warning "Environment file already exists. Using existing configuration."
    fi
    
    # Step 4: Build and start services
    log_info "Step 4/6: Building Docker images and starting services..."
    
    docker-compose down 2>/dev/null || true
    docker-compose up -d --build
    
    log_success "Services started"
    
    # Step 5: Wait for services to be healthy
    log_info "Step 5/6: Waiting for services to become healthy..."
    
    max_attempts=60
    attempt=0
    
    while [ $attempt -lt $max_attempts ]; do
        if curl -f http://localhost:8000/api/health >/dev/null 2>&1; then
            log_success "Backend is healthy"
            break
        fi
        
        attempt=$((attempt + 1))
        if [ $((attempt % 10)) -eq 0 ]; then
            log_info "Waiting for backend... ($attempt/$max_attempts)"
        fi
        sleep 1
    done
    
    if [ $attempt -eq $max_attempts ]; then
        log_error "Backend did not become healthy. Check logs with: docker-compose logs backend"
        exit 1
    fi
    
    # Step 6: Display access information
    log_info "Step 6/6: Deployment complete!"
    
    echo ""
    echo -e "${GREEN}╔════════════════════════════════════════════════════════════════╗"
    echo "║                    🎉 DEPLOYMENT SUCCESSFUL 🎉                    ║"
    echo "╚════════════════════════════════════════════════════════════════╝${NC}"
    echo ""
    
    echo -e "${YELLOW}Access the Saudi Genome platform at:${NC}"
    echo ""
    echo -e "  ${BLUE}Frontend (Flutter Web)${NC}"
    echo -e "  URL: ${GREEN}http://localhost${NC}"
    echo ""
    echo -e "  ${BLUE}Backend API${NC}"
    echo -e "  URL: ${GREEN}http://localhost:8000${NC}"
    echo -e "  Docs: ${GREEN}http://localhost:8000/docs${NC}"
    echo ""
    echo -e "  ${BLUE}Database Management (pgAdmin)${NC}"
    echo -e "  URL: ${GREEN}http://localhost:5050${NC}"
    echo -e "  Email: ${GREEN}admin@saudi-genome.local${NC}"
    echo -e "  Password: ${GREEN}admin_password${NC}"
    echo ""
    echo -e "  ${BLUE}Redis Cache${NC}"
    echo -e "  Host: ${GREEN}localhost:6379${NC}"
    echo ""
    echo -e "  ${BLUE}PostgreSQL Database${NC}"
    echo -e "  Host: ${GREEN}saudi-genome-db:5432${NC}"
    echo -e "  User: ${GREEN}admin${NC}"
    echo -e "  Password: ${GREEN}securepass123${NC}"
    echo -e "  Database: ${GREEN}saudi_genome${NC}"
    echo ""
    
    echo -e "${YELLOW}Quick Start Guide:${NC}"
    echo ""
    echo "  1. Open ${GREEN}http://localhost${NC} in your browser"
    echo "  2. Upload test data from ${GREEN}test_data/${NC} directory:"
    echo "     - P001_LuminalA/P001_LuminalA.vcf (Luminal A - moderate risk)"
    echo "     - P002_HER2Plus/P002_HER2Plus.vcf (HER2+ - high risk)"
    echo "     - P003_TNBC/P003_TNBC.vcf (TNBC - highest risk)"
    echo "  3. Optionally add expression and ctDNA files"
    echo "  4. Click 'Start Analysis' to run full multi-omics pipeline"
    echo "  5. View results with charts, variant tables, and recommendations"
    echo "  6. Export PDF report for clinical use"
    echo ""
    
    echo -e "${YELLOW}Useful Commands:${NC}"
    echo ""
    echo "  View service logs:"
    echo "    ${GREEN}docker-compose logs -f backend${NC}"
    echo "    ${GREEN}docker-compose logs -f frontend${NC}"
    echo ""
    echo "  Stop services:"
    echo "    ${GREEN}docker-compose down${NC}"
    echo ""
    echo "  Reset and start fresh:"
    echo "    ${GREEN}docker-compose down -v && docker-compose up -d${NC}"
    echo ""
    echo "  Check service health:"
    echo "    ${GREEN}curl http://localhost:8000/api/health${NC}"
    echo ""
    echo "  Access database:"
    echo "    ${GREEN}docker exec -it saudi-genome-db psql -U admin -d saudi_genome${NC}"
    echo ""
    
    echo -e "${YELLOW}Documentation:${NC}"
    echo "  • API Reference: ${GREEN}http://localhost:8000/docs${NC}"
    echo "  • Deployment Guide: See DEPLOYMENT_GUIDE.md"
    echo "  • Clinical Interpretation: See docs/CLINICAL_INTERPRETATION.md"
    echo ""
    
    echo -e "${YELLOW}Support:${NC}"
    echo "  If services fail to start:"
    echo "    1. Check Docker is running: ${GREEN}docker ps${NC}"
    echo "    2. View backend logs: ${GREEN}docker-compose logs backend${NC}"
    echo "    3. Ensure ports are not in use: ${GREEN}lsof -i :8000${NC}"
    echo ""
    
    log_success "Saudi Genome platform is ready to use! 🚀"
}

# ============================================================================
# ERROR HANDLING
# ============================================================================

trap 'log_error "Deployment failed"; exit 1' ERR

# ============================================================================
# RUN MAIN
# ============================================================================

main "$@"
