FROM hanyghazal79/saudi-genome-backend:latest

ENV PORT=7860
ENV BACKEND_PORT=7860

EXPOSE 7860

CMD ["uvicorn", "api.main:app", "--host", "0.0.0.0", "--port", "7860"]
