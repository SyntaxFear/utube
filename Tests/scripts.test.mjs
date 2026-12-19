// Run with: node --test Tests/*.mjs
import test from 'node:test';
import assert from 'node:assert/strict';
import vm from 'node:vm';
import { readFileSync } from 'node:fs';

const source = (name) => readFileSync(new URL(`../App/Web/${name}.js`, import.meta.url), 'utf8');

function adPage() {
  const ctx = vm.createContext({ setInterval() {}, document: { querySelector: () => null }, atob, btoa });
  vm.runInContext(`var window = globalThis; class Response { constructor(t) { this.t = t; } text() { return Promise.resolve(this.t); } } globalThis.Response = Response;`, ctx);
  vm.runInContext(source('adblock'), ctx);
  return ctx;
}
const player = { adPlacements: [1], adSlots: [2], playerAds: [3], videoDetails: { title: 'Song' } };

