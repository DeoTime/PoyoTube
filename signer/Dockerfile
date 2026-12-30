# zsign signs an iPad app without a Mac. It is built from one known commit (v1.1.3).
FROM python:3.13-slim-bookworm AS build
RUN apt-get update && apt-get install -y --no-install-recommends git g++ make pkg-config libssl-dev zlib1g-dev libminizip-dev ca-certificates
RUN git init -q /zsign && cd /zsign \
  && git fetch -q --depth 1 https://github.com/zhlynn/zsign.git 9299685bab7ef99827e06e5dfda93af747386590 && git checkout -q FETCH_HEAD \
  && cd build/linux && make -j2

FROM python:3.13-slim-bookworm
RUN apt-get update && apt-get install -y --no-install-recommends openssl libminizip1 zlib1g zstd ca-certificates && rm -rf /var/lib/apt/lists/* \
  && pip install --no-cache-dir --root-user-action=ignore pillow==11.3.0
COPY --from=build /zsign/bin/zsign /usr/local/bin/zsign
COPY sign.py serve.py make_ipa.py icon.png /app/
WORKDIR /tmp
RUN chmod -R a+rX /app
