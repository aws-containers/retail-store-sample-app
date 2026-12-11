// S7-M02: load test for the ui service (about 8 minutes)
import http from 'k6/http';
import { check, sleep } from 'k6';

const BASE_URL = __ENV.BASE_URL;

export const options = {
  discardResponseBodies: true,
  stages: [
    { duration: '1m', target: 20 },  // warm up
    { duration: '2m', target: 80 },  // ramp up
    { duration: '4m', target: 80 },  // hold
    { duration: '1m', target: 0 },   // stop
  ],
  thresholds: {
    http_req_failed: ['rate<0.05'],
    http_req_duration: ['p(95)<2000'],
  },
};

export default function () {
  // without this header "/" returns a small ASCII text instead of the real page
  const params = { headers: { Accept: 'text/html' } };
  for (const path of ['/', '/catalog']) {
    const res = http.get(`${BASE_URL}${path}`, params);
    check(res, { 'status is 200': (r) => r.status === 200 });
  }
  sleep(1);
}