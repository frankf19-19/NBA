/* 手機小工具用的精簡資料:widget-feed.json
   只讀已凍結的賽前預測(seed/pregame-*.json)與 calib.json 的戰績,不改任何預測。 */
const fs=require('fs'),path=require('path');
const ROOT=path.join(__dirname,'..'),rd=f=>{try{return JSON.parse(fs.readFileSync(path.join(ROOT,f),'utf8'));}catch(e){return null;}};
const short=n=>{const s=String(n||''),m=/(Trail Blazers|Timberwolves|76ers|[A-Za-z]+)$/.exec(s);return m?m[1]:s;};
const surname=n=>{const a=String(n).trim().split(/\s+/);let i=a.length-1;while(i>0&&/^(Jr\.?|Sr\.?|II|III|IV|V)$/.test(a[i]))i--;return a[i];};
const parse=list=>(Array.isArray(list)?list:[]).map(s=>/^(.+?)[(（]場均\s*([\d.]+)\s*分[,，]\s*(.+?)[)）]$/.exec(String(s))).filter(Boolean).sort((x,y)=>y[2]-x[2]);
// 確定缺陣:場均 8 分以上,每隊最多 4 人;出賽存疑/機率低:場均 10 分以上,每隊最多 2 人
const outs=list=>parse(list).filter(m=>/確定缺陣/.test(m[3])&&+m[2]>=8).slice(0,4).map(m=>surname(m[1]));
const ques=list=>parse(list).filter(m=>/出賽存疑|出賽機率低/.test(m[3])&&+m[2]>=10).slice(0,2).map(m=>surname(m[1]));
function build(now=Date.now()){
  const files=fs.readdirSync(path.join(ROOT,'seed')).filter(f=>/^pregame-\d+\.json$/.test(f)).sort();
  const P=files.length?rd('seed/'+files[files.length-1])||{}:{};
  const et=new Intl.DateTimeFormat('en-CA',{timeZone:'America/New_York'}).format(new Date(now-864e5));   // 美東昨天
  const games=Object.entries(P).filter(([,g])=>g&&g.d>=et&&g.tip&&g.p!=null&&g.mb!=null)
    .map(([id,g])=>({id,d:g.d,tip:g.tip,a:short(g.aw),h:short(g.hm),p:Math.round(g.p*100)/100,mb:g.mb,mm:Math.round(g.mm*10)/10,ao:outs(g.an),ho:outs(g.hn),aq:ques(g.an),hq:ques(g.hn)}))
    .sort((x,y)=>x.tip<y.tip?-1:x.tip>y.tip?1:x.id<y.id?-1:1).slice(0,40);
  const C=rd('calib.json')||{},L=(C.ledger||[]).filter(e=>e.pg&&e.am!=null&&e.am!==0);
  const sy=L.length?L[L.length-1].sy:null,S=L.filter(e=>e.sy===sy);
  const sum=a=>({n:a.length,w:a.filter(e=>e.hit).length,f:a.filter(e=>e.mbh).length,mae:(m=>m.length?Math.round(m.reduce((s,e)=>s+Math.abs(e.pg.mm-e.am),0)/m.length*10)/10:null)(a.filter(e=>Number.isFinite(e.pg.mm)))});
  return {at:new Date(now).toISOString(),games,season:sum(S),recent:S.slice(-28).map(e=>e.mbh?2:e.hit?1:0)};
}
if(require.main===module){const out=build();fs.writeFileSync(path.join(ROOT,'widget-feed.json'),JSON.stringify(out));console.log('widget-feed.json',out.games.length,'場',JSON.stringify(out.season));}
module.exports={build,short,surname,outs,ques};
