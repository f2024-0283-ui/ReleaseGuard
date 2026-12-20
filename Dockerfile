FROM python:3.12-slim AS dependencies
WORKDIR /source
COPY . .
RUN python -m venv /opt/venv \
    && mkdir /opt/releaseguard \
    && if [ -f app/main.py ] && [ -f requirements.txt ]; then \
         cp -r app /opt/releaseguard/app; \
         cp requirements.txt /opt/releaseguard/requirements.txt; \
         printf 'app.main:app\n' > /opt/releaseguard/wsgi-target; \
       elif [ -f flask-app/app.py ] && [ -f flask-app/requirements.txt ]; then \
         cp -r flask-app/. /opt/releaseguard/; \
         printf 'app:app\n' > /opt/releaseguard/wsgi-target; \
       else \
         echo "Missing the ReleaseGuard Flask application and requirements" >&2; exit 1; \
       fi \
    && /opt/venv/bin/pip install --no-cache-dir -r /opt/releaseguard/requirements.txt gunicorn==23.0.0

FROM python:3.12-slim
ENV PATH="/opt/venv/bin:${PATH}" PYTHONUNBUFFERED=1 PYTHONDONTWRITEBYTECODE=1
WORKDIR /opt/releaseguard
RUN groupadd --gid 10001 releaseguard \
    && useradd --no-log-init --uid 10001 --gid 10001 releaseguard
COPY --from=dependencies /opt/venv /opt/venv
COPY --from=dependencies /opt/releaseguard /opt/releaseguard
USER 10001:10001
EXPOSE 5000
HEALTHCHECK --interval=10s --timeout=4s --start-period=10s --retries=3 \
    CMD ["python", "-c", "from urllib.request import urlopen; urlopen('http://127.0.0.1:5000/health', timeout=3).close()"]
# One process keeps the in-memory prometheus_client counters consistent.
CMD ["sh", "-ec", "exec gunicorn --bind 0.0.0.0:5000 --workers 1 --threads 4 --access-logfile - \"$(cat wsgi-target)\""]
