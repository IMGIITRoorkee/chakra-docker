# Python 3.12 and Java 11 for the chakra-core Flask wrapper and the transpiler jar
FROM python:3.12.16-slim-bookworm

LABEL maintainer="IMG, IIT Roorkee <https://img.channeli.in>"

# Debian 12 ships only Java 17; keep the Java 11 runtime the jar is built for and has always run on
ENV JAVA_HOME=/opt/java/openjdk
ENV PATH="${JAVA_HOME}/bin:${PATH}"
COPY --from=eclipse-temurin:11.0.33.1_1-jre /opt/java/openjdk /opt/java/openjdk

# The image's default directory, named so the relative paths below are explicit
WORKDIR /

COPY ./requirements.txt ./requirements.txt
RUN pip install --no-cache-dir -r requirements.txt gunicorn==23.0.0

ENV HOME=/tmp
