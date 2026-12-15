import { test } from 'node:test';
import assert from 'node:assert/strict';
import { calculate, saleDates } from '../src/domain/orders.ts';

test('250 g pickup matches the advertised price and 50% deposit',()=>{
 const result=calculate(250,'pickup');
 assert.deepEqual(result,{chicken:10500,delivery:0,total:10500,deposit:5250,balance:5250});
});
test('free weight increments are not required for price calculation',()=>{
 const result=calculate(350,'pickup');
 assert.equal(result.chicken,14700);assert.equal(result.deposit,7350);
});
test('delivery fee is added to total but excluded from deposit',()=>{
 const result=calculate(500,'delivery');
 assert.deepEqual(result,{chicken:21000,delivery:4000,total:25000,deposit:10500,balance:14500});
});
test('Christmas session has no delivery option',()=>{
 assert.equal(saleDates.find(d=>d.id==='2026-12-25')?.delivery,false);
});
