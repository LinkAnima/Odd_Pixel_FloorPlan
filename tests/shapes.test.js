const C=require('./.core.js');const a=require('assert');
const cross={name:'X',w:3,d:3,mask:['010','111','010'],color:'#aaaaaa',props:[]};
const L={name:'L',w:2,d:3,mask:['10','10','11'],color:'#aaaaaa',props:[]};
const parts={x:cross,l:L};
a.deepStrictEqual(C.cellsOf({part:'x',x:0,y:0,rot:0},cross).length,5);
// L rot1 (clockwise): rows become... footprint 3x2
const lc=C.cellsOf({part:'l',x:0,y:0,rot:1},L).map(c=>c.join(',')).sort();
a.deepStrictEqual(lc,['0,0','0,1','1,0','2,0'].sort());
// two crosses interlock: cross at 0,0 and another at 2,1 (corner cells overlap empty)
const g={w:10,h:10}; const ps=[{part:'x',x:0,y:0,rot:0}];
a.ok(C.canPlace(ps,parts,g,{part:'x',x:2,y:1,rot:0}));          // shares only empty corner (2,1)? cell (2,1) filled in A, (2,1) is B's (0,0) empty → ok
a.ok(!C.canPlace(ps,parts,g,{part:'x',x:1,y:1,rot:0}));         // centre overlaps
a.strictEqual(C.pieceAt(ps,parts,0,0),-1); a.strictEqual(C.pieceAt(ps,parts,1,0),0);
// a 1x1 fits in the cross's empty corner
a.ok(C.canPlace(ps,{...parts,t:{w:1,d:1,mask:null}},g,{part:'t',x:0,y:0,rot:0}));
// validation
a.throws(()=>C.cleanMask(['000','010','000'],3,3),/four sides/);
a.strictEqual(C.cleanMask(['11','11'],2,2),null);
a.throws(()=>C.cleanMask(['01'],3,1));
// file round trip
const st=C.normalize({name:'L',grid:g,floorHeight:3,parts:{x:{...cross}},partOrder:['x'],floors:[[{part:'x',x:0,y:0,rot:0,props:{}}]]});
const f=C.toFile(st); a.deepStrictEqual(f.parts.x.shape,['010','111','010']);
a.deepStrictEqual(C.fromFile(JSON.parse(JSON.stringify(f))).parts.x.mask,['010','111','010']);
// edges use real cells: cross at x=7 touching east edge at y 1 only
const st2=C.normalize({name:'L',grid:g,floorHeight:3,parts:{x:{...cross}},partOrder:['x'],floors:[[{part:'x',x:7,y:0,rot:0,props:{}}]]});
a.deepStrictEqual([...C.edgeCells(st2,0,'e')],[1]); a.deepStrictEqual([...C.edgeCells(st2,0,'n')],[8]);
console.log('shapes ok');
