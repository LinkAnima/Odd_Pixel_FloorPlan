const C=require('./.core.js');const a=require('assert');
const parts={t:{name:'T',w:1,d:1,color:'#aaaaaa',scene:'',props:[]},r:{name:'R',w:3,d:2,color:'#aaaaaa',scene:'',props:[]}};
const mk=(pieces,world)=>C.normalize({name:'L',grid:{w:10,h:8},floorHeight:3,parts:JSON.parse(JSON.stringify(parts)),partOrder:['t','r'],floors:[pieces],world});
// A at tile 0,0 ; B at tile 1,0 (east)
const A=mk([{part:'t',x:9,y:0,rot:0},{part:'t',x:9,y:1,rot:0},{part:'r',x:8,y:4,rot:1}],{name:'W',x:0,y:0});
// r rot1 -> footprint 2x3 at x8..9, y4..6
const B=mk([{part:'t',x:0,y:1,rot:0},{part:'t',x:0,y:2,rot:0},{part:'t',x:0,y:5,rot:0},{part:'t',x:0,y:6,rot:0}],{name:'W',x:1,y:0});
a.deepStrictEqual([...C.edgeCells(A,0,'e')].sort(),[0,1,4,5,6]);
const r=C.seams(A,B,'e',0);
a.deepStrictEqual(r.segments,[{from:0,to:0,status:'open-there'},{from:1,to:1,status:'joined'},{from:2,to:2,status:'open-here'},{from:4,to:4,status:'open-there'},{from:5,to:6,status:'joined'}]);
// mirror check from B's side
const r2=C.seams(B,A,'w',0);a.deepStrictEqual(r2.segments.map(s=>s.status),['open-here','joined','open-there','open-here','joined']);
// mismatch
const Cc=mk([], {name:'W',x:0,y:1}); Cc.grid={w:10,h:9};
a.ok(C.seams(A,Cc,'e',0).mismatch); a.ok(!C.seams(A,Cc,'s',0).mismatch);
// world round trip
const f=C.toFile(A);a.deepStrictEqual(f.world,{name:'W',tile:[0,0],tile_size:[10,8]});
a.deepStrictEqual(C.fromFile(JSON.parse(JSON.stringify(f))).world,{name:'W',x:0,y:0});
a.strictEqual(C.cleanWorld({name:'',x:0,y:0}),null);
console.log('world ok');
