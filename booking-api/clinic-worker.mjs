import combined from './worker.mjs';

// This deployment exposes the authenticated clinic only, not the separate D1 intake.
export default {
  async fetch(request, env) {
    if (new URL(request.url).pathname !== '/v1/clinic') {
      return Response.json({message: 'Not found.'}, {
        status: 404, headers: {'Cache-Control': 'no-store'}
      });
    }
    return combined.fetch(request, env);
  }
};
