// Input-only navigation: leave the soccer goal by walking around the front edge.
module.exports=({n,s,e,keys,memory:m})=>{
 if(s.checkpoint===4 && s.x<2870 && !m.pastGoal){
  const lower=s.limit_bottomright_y;
  if(!m.goal) m.goal='retreat';
  if(m.goal==='retreat'){if(s.x>2510)return ['ArrowLeft'];m.goal='down'}
  if(m.goal==='down'){if(s.y<lower-10)return ['ArrowDown'];m.goal='right'}
  if(m.goal==='right')return ['ArrowRight'];
 }else if(s.checkpoint===4&&s.x>=2870)m.pastGoal=true;
 if(e?.name===101){
  const dx=e.x-s.x,dir=dx<0?'ArrowLeft':'ArrowRight',result=[];
  if(!m.bossSide||e.y<s.limit_topleft_y+32||e.y>s.limit_bottomright_y-32)m.bossSide=e.y<(s.limit_bottomright_y+s.limit_topleft_y)/2?1:-1;
  const offset=Math.abs(dx)>90?46:13;
  const desired=e.y+m.bossSide*offset;
  if(Math.abs(s.y-desired)>3)result.push(desired>s.y?'ArrowDown':'ArrowUp');
  if(Math.abs(dx)>39||Math.abs(dx)>4&&Math.sign(s.face)!==Math.sign(dx)){
    if(Math.abs(dx)<110||n%52!==4)result.push(dir);
  }
  if(Math.abs(dx)<110&&Math.abs(e.y-s.y)<28&&n%8===0){result.push('a');if(n%32===0)result.push('s')}
  return result;
 }
 return keys;
};
