import {test} from 'node:test';
import assert from 'node:assert/strict';
import {allowedOrigins} from '../../../supabase/functions/finpilot/cors.ts';

test('A Railway-only deployment setting cannot block the published Vercel app', () => {
  const origins = allowedOrigins('https://vadarod-hackathon-production.up.railway.app');
  assert.ok(origins.includes('https://vadarod-hackathon-pi.vercel.app'));
  assert.ok(origins.includes('https://vadarod-hackathon-production.up.railway.app'));
  assert.ok(!origins.includes('https://unrelated.example'));
  assert.ok(!origins.includes('https://vadarod-hackathon-pi.vercel.app.unrelated.example'));
});
test('Explicit extra origins are trimmed and de-duplicated', () => {
  assert.equal(allowedOrigins(' https://demo.example, https://demo.example ').filter(x=>x==='https://demo.example').length,1);
});
