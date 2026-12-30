// Passes every request on to serve.py over a private Workers VPC service.
export default {
  async fetch(request, env) {
    const url = new URL(request.url);
    url.protocol = 'http:';   // the tunnel is what is encrypted
    try {
      return await env.SIGNER.fetch(url.href, { method: request.method, headers: request.headers, redirect: 'manual' });
    } catch {
      return new Response('The signer can’t be reached right now.', { status: 503, headers: { 'Retry-After': '30' } });
    }
  },
};
