import { test } from 'node:test';
import assert from 'node:assert/strict';
import * as catalog from '../src/data/mock.ts';
import { readSnapshot } from '../src/lib/snapshot.ts';

const snapshot = {
  simulation: true, catalog,
  accounts: [{id:'demo', name:'Расчётный счёт', number:'BY…', currency:'BYN', balance:18450.75}],
  operations: [], documents: [],
};
test('Both deployed dashboard response formats initialize the same session', () => {
  assert.equal(readSnapshot(snapshot), snapshot);
  assert.equal(readSnapshot({snapshot}), snapshot);
});
test('Incomplete backend responses cannot initialize banking screens', () => {
  for (const data of [null, {}, {status:'ok'}, {...snapshot,accounts:[]},
    {...snapshot,operations:null}, {...snapshot,catalog:null}, {...snapshot, accounts:[{...snapshot.accounts[0],balance:null}]}]) {
    assert.throws(() => readSnapshot(data), /Повторите подключение/);
  }
});
