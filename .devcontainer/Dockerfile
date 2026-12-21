FROM ruby:4.0.10-alpine3.24

ENV APP_HOME=/app
RUN mkdir -p $APP_HOME

WORKDIR $APP_HOME

# Add the timezone (rails-build image) as it's not configured by default in Alpine
RUN apk add --update --no-cache tzdata \
  && cp /usr/share/zoneinfo/Europe/London /etc/localtime \
  && echo "Europe/London" > /etc/timezone

# Copy files needed for bundle install
COPY ../.tool-versions ../Gemfile ../Gemfile.lock ./

# Install build deps (temporary) + runtime deps
RUN apk add --update --no-cache --virtual build-dependencies \
      build-base \
      postgresql-dev \
      git \
  && apk add --update --no-cache \
      libpq \
      yarn \
      shared-mime-info \
      'sqlite-libs>=3.54.1-r1' \
      'glib>=2.88.4-r1' \
      git \
      libc6-compat \
      yaml-dev \
      icu-dev \
      zlib=1.3.2-r1 \
      zlib-dev=1.3.2-r1 \
      'libxml2>=2.13.9-r4' \
      libxml2-dev \
      libxslt-dev \
  && bundle install --jobs=4 \
  && rm -rf /usr/local/bundle/cache \
  && apk del build-dependencies

# Install corepack and enable yarn
RUN yarn global add corepack@0.34.0
RUN corepack enable && corepack prepare yarn@4.9.1 --activate

# Install node packages defined in package.json
COPY ../package.json ../yarn.lock ./
RUN yarn install --immutable

# Ensure PATH is set properly in shell
RUN echo 'export PATH=/usr/local/bin:$PATH' > /root/.ashrc
ENV ENV="/root/.ashrc"

# Set commit SHA at build time
ARG COMMIT_SHA
ENV COMMIT_SHA=$COMMIT_SHA
