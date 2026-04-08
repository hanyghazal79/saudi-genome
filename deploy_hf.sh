#!/bin/bash
set -e

echo "🚀 Saudi Genome - Hugging Face Deployment"

# Colors
GREEN='\033[0;32m'
BLUE='\033[0;34m'
YELLOW='\033[1;33m'
RED='\033[0;31m'
NC='\033[0m'

# Get HF username if not set
if [ -z "$HF_USERNAME" ]; then
    HF_USERNAME=$(huggingface-cli whoami | head -n 1)
    if [ -z "$HF_USERNAME" ]; then
        echo -e "${RED}❌ Not logged in. Run: huggingface-cli login${NC}"
        exit 1
    fi
fi

echo -e "${BLUE}Using HF username: ${HF_USERNAME}${NC}"

# Step 1: Build Flutter Web
echo -e "${BLUE}Step 1: Building Flutter Web...${NC}"
cd frontend
flutter pub get
flutter build web --release
cd ..

# Step 2: Verify build output
if [ ! -d "frontend/build/web" ]; then
    echo -e "${RED}❌ Flutter build failed - no build/web directory${NC}"
    exit 1
fi
echo -e "${GREEN}✓ Flutter web build complete${NC}"

# Step 3: Check Hugging Face CLI
echo -e "${BLUE}Step 2: Checking HF authentication...${NC}"
huggingface-cli whoami || (echo -e "${RED}❌ Please login first: huggingface-cli login${NC}" && exit 1)

# Step 4: Space configuration
SPACE_NAME="saudi-genome-api"
echo -e "${BLUE}Step 3: Configuring Space: ${SPACE_NAME}${NC}"

# Step 5: Initialize git and push
echo -e "${BLUE}Step 4: Deploying to Hugging Face...${NC}"

# Initialize git if needed
if [ ! -d ".git" ]; then
    git init
fi

# Configure git user if not set
git config user.email "deploy@saudi-genome.local" 2>/dev/null || true
git config user.name "Deploy Script" 2>/dev/null || true

# Add all files
git add .

# Commit changes
git commit -m "Deploy: $(date '+%Y-%m-%d %H:%M:%S')" 2>/dev/null || echo -e "${YELLOW}No changes to commit${NC}"

# Remove old remotes
git remote remove origin 2>/dev/null || true
git remote remove hf-origin 2>/dev/null || true

# Add correct remote (FIXED: no spaces!)
REMOTE_URL="https://huggingface.co/spaces/${HF_USERNAME}/${SPACE_NAME}.git"
echo -e "${BLUE}Adding remote: ${REMOTE_URL}${NC}"

git remote add origin "${REMOTE_URL}"

# Push to Space
echo -e "${YELLOW}Pushing to Hugging Face...${NC}"
git push -u origin main --force || git push -u origin master --force

echo -e "${GREEN}✓ Deployment complete!${NC}"
echo ""
echo -e "${YELLOW}Your app will be available at:${NC}"
echo -e "  ${GREEN}https://${HF_USERNAME}-${SPACE_NAME}.hf.space${NC}"
echo ""
echo -e "${YELLOW}Note: First startup takes 2-3 minutes (Docker build)${NC}"
echo -e "${YELLOW}Check logs at: https://huggingface.co/spaces/${HF_USERNAME}/${SPACE_NAME}/logs${NC}"