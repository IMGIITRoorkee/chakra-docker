# syntax=docker/dockerfile:1

FROM python:3.12.16-slim-bookworm AS builder

WORKDIR /

# Build dependencies only
RUN apt-get update \
    && apt-get install -y --no-install-recommends \
        build-essential \
        gcc \
        libpq-dev \
        libffi-dev \
    && rm -rf /var/lib/apt/lists/*

COPY ./requirements.txt ./requirements.txt

RUN pip install --no-cache-dir --upgrade pip \
    && pip wheel --no-cache-dir --wheel-dir=/wheels -r requirements.txt


FROM python:3.12.16-slim-bookworm AS runtime

LABEL maintainer="IMG, IIT Roorkee <https://img.channeli.in>"

# Runtime dependencies only
RUN apt-get update \
    && apt-get install -y --no-install-recommends \
        libpq5 \
        libffi8 \
        file \
    && rm -rf /var/lib/apt/lists/*

# Install Python dependencies from builder wheels
WORKDIR /

COPY ./requirements.txt ./requirements.txt

RUN --mount=type=bind,from=builder,source=/wheels,target=/wheels \
    pip install --no-cache-dir --upgrade pip \
    && pip install --no-cache-dir "setuptools<82" \
    && pip install --no-cache-dir --no-index --find-links=/wheels -r requirements.txt

# Create a non-root user
RUN groupadd --system django && useradd --system --gid django django

# Create application directories and preserve permissions
RUN mkdir -p /media_files /static_backend /reverse_proxy_configurations \
        /website /supervisor.d \
        /web_server_logs/supervisord_logs \
        /web_server_logs/gunicorn_logs \
        /web_server_logs/daphne_logs \
        /web_server_logs/server_logs \
        /.history \
    && chown -R django:django /media_files /static_backend \
        /reverse_proxy_configurations /website /supervisor.d \
        /web_server_logs /.history \
    && chmod -R o+rw /media_files /static_backend \
        /reverse_proxy_configurations /website /supervisor.d \
        /web_server_logs \
    && chmod -R o+r /.history
    && chmod -R o+r /.history

VOLUME /media_files /website /web_server_logs /supervisor.d /.history /static_backend

COPY ./supervisord.conf ./supervisord.conf
COPY ./gunicorn_config.py ./gunicorn_config.py

ENV PYTHONPATH="/chakra-backend:"
ENV HISTFILE="/.history/.bash_history"
ENV IPYTHONDIR="/.history/.ipython/"

RUN echo "PS1='docker@\$NAME:\w\$ '" >> /etc/bash.bashrc

WORKDIR /chakra-backend
