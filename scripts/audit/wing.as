fb.damageSide=function(){};
fb.auditHit=function(s){_level0.lifeControl({target:this.actor(s),d_rate:0.25});};
fb.auditSpend=function(s){_level0.powerControl({target:this.actor(s),action:"dec"});};

fb.context=function(){
 var r=_level0;
 return [r._currentframe,typeof(r.startGame),typeof(r.selectOK),r.charSelect_P1,r.charSelect_P2,r.isLoadRole,r.roleImportAll,r.P1_mc,r.P1_role,r.battleStarted,r.bgID,r.charSelect_mc,typeof(r.resetData),typeof(r.lifeControl),r.P1_type,this.pending,this.phase,this.at,this.tick,r.isLoadStage,r.depth_stage,r.stage_mc,r.stage_mc._width,r.stage_mc._visible,r.stage_mc._alpha,r.stage_mc._x,r.stage_mc._y,r.stage_mc.getDepth(),r.stage_mc._currentframe,r.stage_mc._totalframes,typeof(_global.Stage_control2.prototype.init),r.stageControl_mc.bgMCArray.length,r.stageControl_mc.bg_base,r.stageControl_mc.bg_base._width,r.stageControl_mc.bg_base._x,r.stageControl_mc.bg_base._y].join("|");
};
flash.external.ExternalInterface.addCallback("fbContext",fb,fb.context);

fb.moves=function(side){
 var o=this.actor(side);
 var buf=[];
 for(var k in o.superList) buf.push(k);
 var a=[];
 for(var i=0;i<o.skill_array.length;i++)a.push(o.skill_mapping[i]+":"+o.skill_array[i].join(","));
 return [o._roleName,buf.join(","),a.join(";"),o.u,o.d,o.b,o.f,o.p,o.k,o.p_l,o.k_l,o.s,o.s2].join("|");
};
flash.external.ExternalInterface.addCallback("fbMoves",fb,fb.moves);
