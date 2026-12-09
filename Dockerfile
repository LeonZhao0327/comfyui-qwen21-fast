FROM huchukato/comfyui-qwenvl-runpod:ltx25-qwen21

COPY qwen21-entrypoint.sh /usr/local/bin/qwen21-entrypoint.sh
RUN chmod +x /usr/local/bin/qwen21-entrypoint.sh

ENTRYPOINT ["/usr/local/bin/qwen21-entrypoint.sh"]
