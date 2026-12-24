FROM python:3.12-slim
WORKDIR /app
COPY backend/bayt_ai/requirements.txt ./requirements.txt
RUN pip install --no-cache-dir -r requirements.txt
COPY assets/data ./assets/data
COPY backend/bayt_ai ./backend/bayt_ai
EXPOSE 8000
CMD ["uvicorn", "backend.bayt_ai.server:app", "--host", "0.0.0.0", "--port", "8000"]
