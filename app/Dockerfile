# ---- Stage 1: install dependencies ----
FROM python:3.13-alpine AS build
WORKDIR /src
COPY requirements.txt .
RUN pip install --no-cache-dir --prefix=/install -r requirements.txt

# ---- Stage 2: the small final image ----
FROM python:3.13-alpine
ENV PYTHONDONTWRITEBYTECODE=1 \
    PYTHONUNBUFFERED=1

# Apply the latest Alpine security patches
RUN apk upgrade --no-cache

# Remove pip and its bundled installer from the runtime image:
# the app never installs packages at runtime, and pip's bundled copies of
# urllib3 / msgpack / setuptools were the only HIGH findings in the image scan
RUN pip uninstall -y pip && rm -rf /usr/local/lib/python3.13/ensurepip

# Run as a normal user, not root
RUN adduser -D -H -u 10001 -s /sbin/nologin app

COPY --from=build /install /usr/local
WORKDIR /app
COPY main.py .

USER 10001
EXPOSE 8080
CMD ["uvicorn", "main:app", "--host", "0.0.0.0", "--port", "8080"]