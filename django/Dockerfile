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

RUN pip install --no-cache-dir pip==26.3.1 \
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

# supervisor still imports pkg_resources, which setuptools 82 removed
RUN --mount=type=bind,from=builder,source=/wheels,target=/wheels \
    pip install --no-cache-dir pip==26.3.1 \
    && pip install --no-cache-dir setuptools==81.0.0 \
    && pip install --no-cache-dir supervisor==4.3.0 \
    && pip install --no-cache-dir --no-index --find-links=/wheels -r requirements.txt

# Create a non-root user
RUN groupadd --system django && useradd --system --gid django django

# Create the media files volume as a directory
RUN mkdir -p /media_files \
    && chown -R django:django /media_files \
    && chmod -R o+rw /media_files

# Create the static_backend volume as a directory
RUN mkdir -p /static_backend \
    && chown -R django:django /static_backend \
    && chmod -R o+rw /static_backend

# Create the reverse proxy conf files volume as a directory
RUN mkdir -p /reverse_proxy_configurations \
    && chown -R django:django /reverse_proxy_configurations \
    && chmod -R o+rw /reverse_proxy_configurations

# Create the personal files volume as a directory
RUN mkdir -p /website \
    && chown -R django:django /website \
    && chmod -R o+rw /website

# Create the supervisor configuration files volume as a directory
RUN mkdir -p /supervisor.d \
    && chown -R django:django /supervisor.d \
    && chmod -R o+rw /supervisor.d

# Create the web server logs volume as a directory
RUN mkdir -p /web_server_logs/supervisord_logs \
    && mkdir -p /web_server_logs/gunicorn_logs \
    && mkdir -p /web_server_logs/daphne_logs \
    && mkdir -p /web_server_logs/server_logs \
    && chown -R django:django /web_server_logs \
    && chmod -R o+rw /web_server_logs

# Create the history volume as a directory
RUN mkdir -p /.history \
    && chown -R django:django /.history \
    && chmod -R o+r /.history
    && chmod -R o+r /.history

# Change the directories into volumes
VOLUME /media_files /website /web_server_logs /supervisor.d /.history /static_backend

# Copy the supervisord.conf file over to the container
COPY ./supervisord.conf ./supervisord.conf

# Copy the gunicorn_config.py file over to the container
COPY ./gunicorn_config.py ./gunicorn_config.py

# Define environment variables
ENV PYTHONPATH="/chakra-backend:"
ENV HISTFILE="/.history/.bash_history"
ENV IPYTHONDIR="/.history/.ipython/"

# Add some terminal jazz
RUN echo "PS1='docker@\$NAME:\w\$ '" >> /etc/bash.bashrc

# Enter the chakra directory
WORKDIR /chakra-backend
