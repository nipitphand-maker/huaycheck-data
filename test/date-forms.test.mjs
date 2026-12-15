import { test } from 'node:test';
import assert from 'node:assert/strict';
import { dateForms } from '../scrape.mjs';

test('dateForms matches GLO next-day shifts (16 Dec 2569 → 17, 1 Jan 2570 → 2)', () => {
  const dec = dateForms({ y: 2026, m: 11, day: 16 });
  assert.ok(dec.includes('16 ธ.ค. 69') && dec.includes('17 ธ.ค. 69') && dec.includes('17/12/69'));
  const jan = dateForms({ y: 2027, m: 0, day: 1 });
  assert.ok(jan.includes('2 ม.ค. 70') && jan.includes('2 มกราคม 2570'));
});
