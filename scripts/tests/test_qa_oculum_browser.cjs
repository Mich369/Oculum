'use strict';
const test=require('node:test');
const assert=require('node:assert/strict');
const {EventEmitter}=require('node:events');
const {monitor}=require('../qa_oculum_browser.cjs');

const origin='http://127.0.0.1:8766';
const catalog='https://api.github.com/repos/Mich369/Oculum/releases/tags/oculum-downloads';
const google='https://accounts.google.com/gsi/client';
const blockedMessage='Failed to load resource: net::ERR_BLOCKED_BY_CLIENT';

async function fixture() {
  const page=new EventEmitter();
  const blocked={};
  let handler,socket;
  const {errors,install}=monitor({
    route:(_,fn)=>{handler=fn;},
    routeWebSocket:(_,fn)=>{socket=fn;}
  },page,origin,blocked);
  await install();
  const request=(url,method='GET')=>handler({
    request:()=>({url:()=>url,method:()=>method}),
    continue:()=>'allowed',abort:reason=>reason
  });
  const log=(url,text=blockedMessage)=>page.emit('console',{
    type:()=>'error',location:()=>({url}),text:()=>text
  });
  return {page,blocked,errors,request,log,socket};
}

test('only the loopback origin is contacted, even for known GET requests',async()=>{
  const {request,log,blocked,errors}=await fixture();
  assert.equal(request(origin+'/main.dart.js'),'allowed');
  for(const url of [catalog,google]){
    assert.equal(request(url),'blockedbyclient');
    log(url);
  }
  assert.deepEqual(blocked,{updateCatalog:1,googleIdentity:1});
  assert.deepEqual(errors,[]);
});

test('other paths, query strings, methods, ports and sockets fail QA',async()=>{
  const {request,blocked,errors,socket}=await fixture();
  for(const url of [catalog+'?variant=other',google+'/other','http://127.0.0.1:8767/']){
    assert.equal(request(url),'blockedbyclient');
  }
  assert.equal(request(catalog,'POST'),'blockedbyclient');
  let closed=false;
  socket({close:()=>{closed=true;}});
  assert.equal(closed,true);
  assert.deepEqual(blocked,{});
  assert.deepEqual(errors,[...Array(4).fill('unexpected-external-request'),'unexpected-websocket']);
});

test('only the exact recorded fallback font can be blocked without an error',async()=>{
  const {request,log,blocked,errors}=await fixture();
  const font='https://fonts.gstatic.com/s/notosanssymbols/v43/rP2up3q65FkAtHfwd-eIS2brbDN6gxP34F9jRRCe4W3gfQ8gb_VFRkzrbQ.woff2';
  assert.equal(request(font),'blockedbyclient');
  log(font,blockedMessage+'.Inspector');
  assert.deepEqual(blocked,{notoSymbols:1});
  assert.deepEqual(errors,[]);
  assert.equal(request(font+'?changed'),'blockedbyclient');
  assert.deepEqual(errors,['unexpected-external-request']);
});

test('only a recorded, deliberately blocked resource console message is exempted',async()=>{
  const {request,log,errors,page}=await fixture();
  log(catalog);
  request(catalog);
  log(catalog,blockedMessage+'.Inspector');
  log(catalog,'Unhandled Exception: '+blockedMessage);
  log(google);
  log(origin+'/main.dart.js');
  page.emit('pageerror',new Error('synthetic'));
  page.emit('response',{ok:()=>false,status:()=>404});
  assert.deepEqual(errors,[...Array(4).fill('console-error'),'pageerror','http-404']);
});
