'use strict';

const test = require('node:test');
const assert = require('node:assert');
const { greet } = require('./greet');

test('returns "Hello, name"', () => {
  assert.strictEqual(greet('Ali'), 'Hello, Ali');
});

test('trims surrounding whitespace', () => {
  assert.strictEqual(greet('  Ali  '), 'Hello, Ali');
});

test('rejects non-string input', () => {
  assert.throws(() => greet(42), { name: 'TypeError', message: 'name must be a string' });
  assert.throws(() => greet(undefined), TypeError);
});

test('rejects empty or blank name', () => {
  assert.throws(() => greet(''), { name: 'RangeError', message: 'name must not be empty' });
  assert.throws(() => greet('   '), RangeError);
});
