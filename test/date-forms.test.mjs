import { test } from 'node:test';
import assert from 'node:assert/strict';
import { dateForms } from '../scrape.mjs';

test('dateForms matches GLO next-day shifts (16 Dec 2569 → 17, 1 Jan 2570 → 2)', () => {
  const dec = dateForms({ y: 2026, m: 11, day: 16 });
  assert.ok(dec.includes('16 ธ.ค. 69') && dec.includes('17 ธ.ค. 69') && dec.includes('17/12/69'));
  const jan = dateForms({ y: 2027, m: 0, day: 1 });
  assert.ok(jan.includes('2 ม.ค. 70') && jan.includes('2 มกราคม 2570'));
});

test('nextDraw keeps the moved draw on its actual day until the result is in', async () => {
  const { nextDraw } = await import('../scrape.mjs');
  const at = (iso) => Date.parse(`${iso}T00:00:00Z`); // 07:00 ICT
  assert.deepEqual(nextDraw(at('2026-12-17'), '2026-12-01'), { y: 2026, m: 11, day: 16 });
  assert.deepEqual(nextDraw(at('2026-12-18'), '2026-12-17'), { y: 2027, m: 0, day: 1 });
  assert.deepEqual(nextDraw(at('2027-01-02'), '2026-12-17'), { y: 2027, m: 0, day: 1 });
  assert.deepEqual(nextDraw(at('2027-03-17'), '2027-03-16'), { y: 2027, m: 3, day: 1 });
  assert.deepEqual(nextDraw(at('2027-01-03'), '2027-01-02'), { y: 2027, m: 0, day: 16 });
});
