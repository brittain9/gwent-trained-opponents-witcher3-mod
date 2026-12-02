internal class GwaiTerminalTactics
{
   private static const ROWS:Array = ["melee","ranged","siege"];
   private static const UNIT_MASK:int = 143;
   private static const BOARD_EFFECTS:Array = [0,27,31,32,33,35,7,21,29,39,40];
   private static const LEADER_EFFECTS:Array = [0,10,22,38,43];

   private static function number(x:*) : Boolean
   {
      return typeof x == "number" && isFinite(Number(x)) && Number(x) >= 0 && Number(x) <= 2147483646 && Number(x) == Math.floor(Number(x));
   }

   private static function hasEff(effects:Array, eff:int) : Boolean
   {
      if(effects == null) return false;
      for(var i:int = 0; i < effects.length; i++) if(int(effects[i]) == eff) return true;
      return false;
   }

   private static function hasHornEff(effects:Array) : Boolean
   {
      return hasEff(effects,27) || hasEff(effects,18) || hasEff(effects,19) || hasEff(effects,20);
   }

   private static function typesMatch(actual:*, expected:int) : Boolean
   {
      if(typeof actual == "number") return actual === expected;
      if(actual == null || typeof actual != "object") return false;
      var names:Array = ["melee","ranged","siege","creature","weather","rowModifier","hero","spy"];
      var bits:Array = [1,2,4,8,16,64,128,256];
      for(var i:int = 0; i < names.length; i++)
         if(typeof actual[names[i]] != "boolean" || actual[names[i]] !== ((expected & int(bits[i])) != 0)) return false;
      return true;
   }

   private static function sameInts(a:*, b:*) : Boolean
   {
      if(!(a is Array) || !(b is Array) || a.length != b.length) return false;
      for(var i:int = 0; i < a.length; i++) if(a[i] !== b[i]) return false;
      return true;
   }

   private static function definition(card:Object, catalog:Object) : Object
   {
      if(card == null || !GwaiTerminalTactics.number(card.template_id) || !catalog.hasOwnProperty(String(card.template_id))) return null;
      var d:Object = catalog[String(card.template_id)];
      if(d == null || card.power !== d.power || !GwaiTerminalTactics.typesMatch(card.types,int(d.types)) || !GwaiTerminalTactics.sameInts(card.effects,d.effects)) return null;
      return d;
   }

   private static function closureSafe(id:Number, catalog:Object) : Boolean
   {
      var todo:Array = [id]; var seen:Object = {}; var count:int = 0;
      while(todo.length > 0)
      {
         var next:* = todo.pop();
         if(!GwaiTerminalTactics.number(next) || !catalog.hasOwnProperty(String(next))) return false;
         if(seen.hasOwnProperty(String(next))) continue;
         if(++count > 256) return false;
         seen[String(next)] = true;
         var d:Object = catalog[String(next)];
         if(!GwaiTerminalTactics.number(d.types) || !(int(d.types) & 8) || !(int(d.types) & 7) || (int(d.types) & ~GwaiTerminalTactics.UNIT_MASK) != 0 ||
            !GwaiTerminalTactics.number(d.power) || d.power > 1000 || !(d.effects is Array) || !(d.summons is Array)) return false;
         for(var e:int = 0; e < d.effects.length; e++) if(d.effects[e] !== 0 && d.effects[e] !== 31) return false;
         if(d.summons.length > 0 && d.effects.indexOf(31) < 0) return false;
         for(var j:int = 0; j < d.summons.length; j++) todo.push(d.summons[j]);
      }
      return true;
   }

   private static function boardSafe(view:Object, catalog:Object) : Boolean
   {
      if(!(view.players is Array) || view.players.length != 2 || !(view.scores is Array) || view.scores.length != 2) return false;
      if(!GwaiTerminalTactics.number(view.scores[0]) || !GwaiTerminalTactics.number(view.scores[1])) return false;
      var seen:Object = {};
      for(var i:int = 0; i < 2; i++)
      {
         var p:Object = view.players[i];
         if(p == null || (p.seat !== 0 && p.seat !== 1) || seen.hasOwnProperty(String(p.seat))) return false;
         seen[String(p.seat)] = true;
         if(p.leader != null)
         {
            var leader:Object = GwaiTerminalTactics.definition(p.leader,catalog);
            if(leader == null || leader.types !== 0 || leader.effects.length != 1) return false;
         }
         if(p.rows == null || p.modifiers == null) return false;
         var total:Number = 0; var boardCount:int = 0;
         for(var r:int = 0; r < GwaiTerminalTactics.ROWS.length; r++)
         {
            var row:String = String(GwaiTerminalTactics.ROWS[r]); var zone:Object = p.rows[row];
            if(zone == null || !(zone.cards is Array)) return false;
            boardCount += zone.cards.length;
            for(var j:int = 0; j < zone.cards.length; j++)
            {
               var c:Object = zone.cards[j]; var d:Object = GwaiTerminalTactics.definition(c,catalog);
               if(d == null || !GwaiTerminalTactics.number(d.types) || !(int(d.types) & 8) || (int(d.types) & ~(GwaiTerminalTactics.UNIT_MASK | 256)) != 0 || !GwaiTerminalTactics.number(d.power) || d.power > 1000 || !(d.effects is Array) || !GwaiTerminalTactics.number(c.score)) return false;
               for(var e:int = 0; e < d.effects.length; e++) if(GwaiTerminalTactics.BOARD_EFFECTS.indexOf(d.effects[e]) < 0) return false;
               total += Number(c.score);
            }
            var modifier:Object = p.modifiers[row];
            if(modifier != null)
            {
               d = GwaiTerminalTactics.definition(modifier,catalog);
               if(d == null || (int(d.types) & 64) == 0 || !hasEff(d.effects as Array,27) || hasEff(d.effects as Array,41)) return false;
            }
         }
         if(boardCount > 100 || total !== view.scores[int(p.seat)]) return false;
      }
      if(!seen.hasOwnProperty("0") || !seen.hasOwnProperty("1") || !(view.weather is Array)) return false;
      for(i = 0; i < view.weather.length; i++)
      {
         d = GwaiTerminalTactics.definition(view.weather[i],catalog);
         if(d == null || d.types !== 16 || !(d.effects is Array) || d.effects.length == 0) return false;
         for(e = 0; e < d.effects.length; e++) if([23,24,25].indexOf(d.effects[e]) < 0) return false;
      }
      return true;
   }

   private static function unitLowerBound(view:Object, players:Object, seat:int, row:String, d:Object) : Number
   {
      var base:Number = Number(d.power);
      if((int(d.types) & 128) != 0) return base;
      var effect:int = 23 + GwaiTerminalTactics.ROWS.indexOf(row); var affected:Boolean = false;
      for(var i:int = 0; i < view.weather.length; i++)
         if(view.weather[i].effects.indexOf(effect) >= 0) affected = true;
      if(!affected) return base;
      var own:Object = players[String(seat)].leader; var other:Object = players[String(1-seat)].leader;
      if(own == null || other == null) return 0;
      if(own.effects[0] === 43 && other.effects[0] !== 22) return Math.floor(base / 2);
      return Math.min(1,base);
   }

   private static function deterministicHandCard(d:Object) : Boolean
   {
      if(d == null || !(d.effects is Array)) return false;
      var types:int = int(d.types);
      var effs:Array = d.effects as Array;
      if((types & 16) != 0)
      {
         for(var i:int = 0; i < effs.length; i++)
         {
            var e:int = int(effs[i]);
            if(e != 23 && e != 24 && e != 25 && e != 30) return false;
         }
         return effs.length > 0;
      }
      if(types == 2048 && hasEff(effs,29)) return true;
      if((types & 64) != 0) return hasEff(effs,27) && !hasEff(effs,41);
      if((types & 8) != 0 && (types & 256) == 0 && (types & ~UNIT_MASK) == 0)
      {
         for(i = 0; i < effs.length; i++)
         {
            e = int(effs[i]);
            if(e != 0 && e != 27 && e != 32 && e != 35 && e != 29 && e != 7 && e != 39 && e != 21) return false;
         }
         return true;
      }
      return false;
   }

   private static function simUnitPower(rowCards:Array, idx:int, weathered:Boolean, modHorn:Boolean, halfW:Boolean, dblSpy:Boolean, catalog:Object) : int
   {
      var tid:int = int(rowCards[idx]);
      var d:Object = catalog[String(tid)];
      if(d == null) return 0;
      var types:int = int(d.types);
      if((types & 8) == 0) return 0;
      var base:int = int(d.power);
      if((types & 128) != 0) return base;
      var wp:int = base;
      if(weathered) wp = halfW ? int(Math.floor(base / 2)) : (base < 1 ? base : 1);
      var sp:int = ((types & 256) != 0 && dblSpy) ? wp * 2 : wp;
      var morale:int = 0;
      var bonds:int = 0;
      var unitHorn:Boolean = false;
      var selfEffs:Array = d.effects as Array;
      var selfSums:Array = d.summons as Array;
      var selfBond:Boolean = hasEff(selfEffs,35);
      for(var j:int = 0; j < rowCards.length; j++)
      {
         if(j == idx) continue;
         var otid:int = int(rowCards[j]);
         var od:Object = catalog[String(otid)];
         if(od == null) continue;
         var oeffs:Array = od.effects as Array;
         if(hasEff(oeffs,32)) morale++;
         if(hasHornEff(oeffs)) unitHorn = true;
         if(j < idx)
         {
            if(selfBond && selfSums != null && selfSums.indexOf(otid) >= 0) bonds++;
         }
         else
         {
            var osum:Array = od.summons as Array;
            if(hasEff(oeffs,35) && osum != null && osum.indexOf(tid) >= 0) bonds++;
         }
      }
      var bh:int = sp + sp * bonds + morale;
      return (modHorn || unitHorn) ? bh * 2 : bh;
   }

   private static function simRowScore(rowCards:Array, weathered:Boolean, modHorn:Boolean, halfW:Boolean, dblSpy:Boolean, catalog:Object) : int
   {
      var total:int = 0;
      for(var i:int = 0; i < rowCards.length; i++) total += simUnitPower(rowCards,i,weathered,modHorn,halfW,dblSpy,catalog);
      return total;
   }

   private static function simRowScorch(rowCards:Array, weathered:Boolean, modHorn:Boolean, halfW:Boolean, dblSpy:Boolean, catalog:Object) : void
   {
      if(simRowScore(rowCards,weathered,modHorn,halfW,dblSpy,catalog) < 10) return;
      var powers:Array = [];
      var maxP:int = 0;
      for(var i:int = 0; i < rowCards.length; i++)
      {
         var d:Object = catalog[String(rowCards[i])];
         var types:int = d != null ? int(d.types) : 0;
         if((types & 8) != 0 && (types & 128) == 0)
         {
            var p:int = simUnitPower(rowCards,i,weathered,modHorn,halfW,dblSpy,catalog);
            powers.push(p);
            if(p > maxP) maxP = p;
         }
         else powers.push(-1);
      }
      if(maxP <= 0) return;
      for(i = rowCards.length - 1; i >= 0; i--) if(int(powers[i]) == maxP) rowCards.splice(i,1);
   }

   private static function simGlobalScorch(st:Object, catalog:Object) : void
   {
      var maxP:int = 0;
      var ownPow:Array = [[],[],[]];
      var oppPow:Array = [[],[],[]];
      for(var r:int = 0; r < 3; r++)
      {
         var rc:Array = st.ownRows[r] as Array;
         for(var i:int = 0; i < rc.length; i++)
         {
            var d:Object = catalog[String(rc[i])];
            var types:int = d != null ? int(d.types) : 0;
            if((types & 8) != 0 && (types & 128) == 0)
            {
               var p:int = simUnitPower(rc,i,Boolean(st.wFlags[r]),Boolean(st.ownModH[r]),Boolean(st.ownHalfW),Boolean(st.dblSpy),catalog);
               (ownPow[r] as Array).push(p);
               if(p > maxP) maxP = p;
            }
            else (ownPow[r] as Array).push(-1);
         }
         rc = st.oppRows[r] as Array;
         for(i = 0; i < rc.length; i++)
         {
            d = catalog[String(rc[i])];
            types = d != null ? int(d.types) : 0;
            if((types & 8) != 0 && (types & 128) == 0)
            {
               p = simUnitPower(rc,i,Boolean(st.wFlags[r]),Boolean(st.oppModH[r]),Boolean(st.oppHalfW),Boolean(st.dblSpy),catalog);
               (oppPow[r] as Array).push(p);
               if(p > maxP) maxP = p;
            }
            else (oppPow[r] as Array).push(-1);
         }
      }
      if(maxP <= 0) return;
      for(r = 0; r < 3; r++)
      {
         rc = st.ownRows[r] as Array;
         var pa:Array = ownPow[r] as Array;
         for(i = rc.length - 1; i >= 0; i--) if(int(pa[i]) == maxP) rc.splice(i,1);
         rc = st.oppRows[r] as Array;
         pa = oppPow[r] as Array;
         for(i = rc.length - 1; i >= 0; i--) if(int(pa[i]) == maxP) rc.splice(i,1);
      }
   }

   private static function cloneSimState(st:Object) : Object
   {
      return {
         ownRows:[(st.ownRows[0] as Array).concat(),(st.ownRows[1] as Array).concat(),(st.ownRows[2] as Array).concat()],
         oppRows:[(st.oppRows[0] as Array).concat(),(st.oppRows[1] as Array).concat(),(st.oppRows[2] as Array).concat()],
         wFlags:[Boolean(st.wFlags[0]),Boolean(st.wFlags[1]),Boolean(st.wFlags[2])],
         ownModH:[Boolean(st.ownModH[0]),Boolean(st.ownModH[1]),Boolean(st.ownModH[2])],
         oppModH:[Boolean(st.oppModH[0]),Boolean(st.oppModH[1]),Boolean(st.oppModH[2])],
         ownHalfW:Boolean(st.ownHalfW),
         oppHalfW:Boolean(st.oppHalfW),
         dblSpy:Boolean(st.dblSpy),
         ownWinsTie:Boolean(st.ownWinsTie)
      };
   }

   private static function applySimMove(st:Object, cand:Object, catalog:Object) : Object
   {
      var nxt:Object = cloneSimState(st);
      var d:Object = cand.def;
      var types:int = int(d.types);
      var effs:Array = d.effects as Array;
      var rid:int = int(cand.rid);
      if((types & 16) != 0)
      {
         if(hasEff(effs,30)) { nxt.wFlags[0] = false; nxt.wFlags[1] = false; nxt.wFlags[2] = false; }
         else
         {
            if(hasEff(effs,23)) nxt.wFlags[0] = true;
            if(hasEff(effs,24)) nxt.wFlags[1] = true;
            if(hasEff(effs,25)) nxt.wFlags[2] = true;
         }
      }
      else if(types == 2048 && hasEff(effs,29))
      {
         simGlobalScorch(nxt,catalog);
      }
      else if((types & 64) != 0)
      {
         if(rid < 0 || rid > 2 || Boolean(nxt.ownModH[rid])) return null;
         nxt.ownModH[rid] = true;
      }
      else if((types & 8) != 0)
      {
         if(rid < 0 || rid > 2) return null;
         (nxt.ownRows[rid] as Array).push(int(d.id));
         if(hasEff(effs,29)) simGlobalScorch(nxt,catalog);
         if(hasEff(effs,7)) simRowScorch(nxt.oppRows[0] as Array,Boolean(nxt.wFlags[0]),Boolean(nxt.oppModH[0]),Boolean(nxt.oppHalfW),Boolean(nxt.dblSpy),catalog);
         if(hasEff(effs,39)) simRowScorch(nxt.oppRows[1] as Array,Boolean(nxt.wFlags[1]),Boolean(nxt.oppModH[1]),Boolean(nxt.oppHalfW),Boolean(nxt.dblSpy),catalog);
         if(hasEff(effs,21)) simRowScorch(nxt.oppRows[2] as Array,Boolean(nxt.wFlags[2]),Boolean(nxt.oppModH[2]),Boolean(nxt.oppHalfW),Boolean(nxt.dblSpy),catalog);
      }
      else return null;
      return nxt;
   }

   private static function simWinsRound(st:Object, catalog:Object) : Boolean
   {
      var ownT:int = 0;
      var oppT:int = 0;
      for(var r:int = 0; r < 3; r++)
      {
         ownT += simRowScore(st.ownRows[r] as Array,Boolean(st.wFlags[r]),Boolean(st.ownModH[r]),Boolean(st.ownHalfW),Boolean(st.dblSpy),catalog);
         oppT += simRowScore(st.oppRows[r] as Array,Boolean(st.wFlags[r]),Boolean(st.oppModH[r]),Boolean(st.oppHalfW),Boolean(st.dblSpy),catalog);
      }
      return ownT > oppT || (ownT == oppT && Boolean(st.ownWinsTie));
   }

   private static function searchPostPassClosure(st:Object, cands:Array, usedMask:int, depthLeft:int, catalog:Object, budget:Object) : Object
   {
      if(depthLeft <= 0 || int(budget.left) <= 0) return null;
      for(var i:int = 0; i < cands.length; i++)
      {
         var c:Object = cands[i];
         var bit:int = 1 << int(c.handIdx);
         if((usedMask & bit) != 0) continue;
         if(int(budget.left) <= 0) return null;
         budget.left = int(budget.left) - 1;
         var nxt:Object = applySimMove(st,c,catalog);
         if(nxt == null) continue;
         if(simWinsRound(nxt,catalog)) return c.action;
         if(depthLeft > 1)
         {
            var deeper:Object = searchPostPassClosure(nxt,cands,usedMask | bit,depthLeft - 1,catalog,budget);
            if(deeper != null) return c.action;
         }
      }
      return null;
   }

   private static function exactMultiStepClosure(view:Object, players:Object, seat:int, other:int, legal:Array, catalog:Object, handMap:Object, profile:String) : Object
   {
      var ownP:Object = players[String(seat)];
      var oppP:Object = players[String(other)];
      var ownLeadEff:int = (ownP.leader != null && ownP.leader.effects is Array && ownP.leader.effects.length > 0) ? int(ownP.leader.effects[0]) : -1;
      var oppLeadEff:int = (oppP.leader != null && oppP.leader.effects is Array && oppP.leader.effects.length > 0) ? int(oppP.leader.effects[0]) : -1;
      var lDis:Boolean = ownLeadEff == 22 || oppLeadEff == 22;
      var baseSt:Object = {
         ownRows:[[],[],[]],
         oppRows:[[],[],[]],
         wFlags:[false,false,false],
         ownModH:[false,false,false],
         oppModH:[false,false,false],
         ownHalfW:!lDis && ownLeadEff == 43,
         oppHalfW:!lDis && oppLeadEff == 43,
         dblSpy:!lDis && (ownLeadEff == 38 || oppLeadEff == 38),
         ownWinsTie:profile == "full-faction-v1" && int(ownP.faction) == 2 && int(oppP.faction) != 2
      };
      for(var wi:int = 0; wi < view.weather.length; wi++)
      {
         var we:Array = view.weather[wi].effects as Array;
         if(hasEff(we,23)) baseSt.wFlags[0] = true;
         if(hasEff(we,24)) baseSt.wFlags[1] = true;
         if(hasEff(we,25)) baseSt.wFlags[2] = true;
      }
      for(var r:int = 0; r < 3; r++)
      {
         var rn:String = String(ROWS[r]);
         var rc:Array = ownP.rows[rn].cards as Array;
         for(var ci:int = 0; ci < rc.length; ci++) (baseSt.ownRows[r] as Array).push(int(rc[ci].template_id));
         rc = oppP.rows[rn].cards as Array;
         for(ci = 0; ci < rc.length; ci++) (baseSt.oppRows[r] as Array).push(int(rc[ci].template_id));
         if(ownP.modifiers[rn] != null) baseSt.ownModH[r] = true;
         if(oppP.modifiers[rn] != null) baseSt.oppModH[r] = true;
      }
      // Sanity check: simulated baseline scores MUST exactly equal observed board scores!
      var checkOwn:int = 0;
      var checkOpp:int = 0;
      for(r = 0; r < 3; r++)
      {
         checkOwn += simRowScore(baseSt.ownRows[r] as Array,Boolean(baseSt.wFlags[r]),Boolean(baseSt.ownModH[r]),Boolean(baseSt.ownHalfW),Boolean(baseSt.dblSpy),catalog);
         checkOpp += simRowScore(baseSt.oppRows[r] as Array,Boolean(baseSt.wFlags[r]),Boolean(baseSt.oppModH[r]),Boolean(baseSt.oppHalfW),Boolean(baseSt.dblSpy),catalog);
      }
      if(checkOwn != int(view.scores[seat]) || checkOpp != int(view.scores[other])) return null;

      // Map each distinct hand instance to a bit index (max 24 cards)
      var instToBit:Object = {};
      var nextBit:int = 0;
      var cands:Array = [];
      for(var i:int = 0; i < legal.length; i++)
      {
         var act:Object = legal[i];
         if(act == null || act.kind != "play" || act.hasOwnProperty("target_instance_id") || !GwaiTerminalTactics.number(act.instance_id)) continue;
         if(act.hasOwnProperty("targetPlayer") && act.targetPlayer !== seat && act.targetPlayer !== -1) continue;
         var held:Object = handMap[String(act.instance_id)];
         if(held == null) continue;
         var d:Object = GwaiTerminalTactics.definition(held,catalog);
         if(!deterministicHandCard(d)) continue;
         var rid:int = act.row != null ? ROWS.indexOf(String(act.row)) : -1;
         if((int(d.types) & 8) != 0 && (rid < 0 || (int(d.types) & (1 << rid)) == 0)) continue;
         if((int(d.types) & 64) != 0 && (rid < 0 || Boolean(baseSt.ownModH[rid]))) continue;
         var ikey:String = String(act.instance_id);
         if(!instToBit.hasOwnProperty(ikey))
         {
            if(nextBit >= 24) continue;
            instToBit[ikey] = nextBit++;
         }
         cands.push({action:act,def:d,rid:rid,handIdx:int(instToBit[ikey])});
      }
      if(cands.length == 0) return null;

      // Iterative deepening: prefer 1-card exact lethal, then 2-card, then 3-card (<=512 evals, <2ms)
      var budget:Object = {left:512};
      var maxDepth:int = cands.length <= 10 ? 3 : 2;
      for(var depth:int = 1; depth <= maxDepth; depth++)
      {
         var found:Object = searchPostPassClosure(baseSt,cands,0,depth,catalog,budget);
         if(found != null) return {action:found,source:"positive-unit-closure"};
         if(int(budget.left) <= 0) break;
      }
      return null;
   }

   public static function certify(view:Object, legal:Array, catalog:Object, profile:String, host:Object, allowMultiStep:Boolean = true) : Object
   {
      try
      {
         if(view == null || host == null || host.ready !== true || host.effectApplying !== false ||
            !GwaiTerminalTactics.number(host.ticket) || Number(host.ticket) <= 0 || host.ticket !== host.capturedTicket ||
            host.actor !== view.seat || host.counter !== view.decision_id) return null;
         if(view.terminal !== false || view.pending_choice !== null || (view.seat !== 0 && view.seat !== 1) ||
            (view.hasOwnProperty("to_move") && view.to_move !== view.seat) || !(legal is Array) ||
            !(view.players is Array) || view.players.length != 2 || !(view.scores is Array) || view.scores.length != 2 ||
            !(view.lives is Array) || view.lives.length != 2) return null;
         var seat:int = int(view.seat); var other:int = 1 - seat; var players:Object = {};
         for(var i:int = 0; i < 2; i++)
         {
            var player:Object = view.players[i];
            if(player == null || (player.seat !== 0 && player.seat !== 1) || players.hasOwnProperty(String(player.seat))) return null;
            players[String(player.seat)] = player;
         }
         if(!players.hasOwnProperty("0") || !players.hasOwnProperty("1") || players[String(seat)].passed !== false || players[String(other)].passed !== true ||
            (view.lives[seat] !== 1 && view.lives[seat] !== 2) || view.lives[other] !== 1 || !GwaiTerminalTactics.number(view.scores[seat]) || !GwaiTerminalTactics.number(view.scores[other])) return null;
         if(profile == "full-faction-v1" && view.scores[seat] === view.scores[other] && players[String(seat)].faction === 2 &&
            [1,3,4,5].indexOf(players[String(other)].faction) >= 0)
         {
            var pass:Object = null;
            for(i = 0; i < legal.length; i++) if(legal[i] != null && legal[i].id === "pass" && legal[i].kind === "pass")
            {
               if(pass != null) return null;
               for(var key:String in legal[i]) if(key != "id" && key != "kind") return null;
               pass = legal[i];
            }
            if(pass != null) return {action:pass,source:"nilfgaard-terminal-pass"};
         }
         if(!allowMultiStep) return null;
         if(!GwaiTerminalTactics.boardSafe(view,catalog) || !(view.hand is Array)) return null;
         var own:Object = players[String(seat)];
         if(!GwaiTerminalTactics.number(own.hand_count) || own.hand_count !== view.hand.length || own.hand_count > 100 ||
            !GwaiTerminalTactics.number(own.deck_count) || own.deck_count > 100) return null;
         var hand:Object = {};
         for(i = 0; i < view.hand.length; i++)
         {
            var held:Object = view.hand[i];
            if(held == null || !GwaiTerminalTactics.number(held.instance_id) || hand.hasOwnProperty(String(held.instance_id))) return null;
            hand[String(held.instance_id)] = held;
         }
         // Fast 1-card positive-unit lower-bound closure (handles Muster chains too!)
         for(i = 0; i < legal.length; i++)
         {
            var action:Object = legal[i];
            if(action == null || action.kind != "play" || GwaiTerminalTactics.ROWS.indexOf(action.row) < 0 || action.hasOwnProperty("target_instance_id") ||
               (action.hasOwnProperty("targetPlayer") && action.targetPlayer !== seat) || !GwaiTerminalTactics.number(action.instance_id)) continue;
            held = hand[String(action.instance_id)];
            if(held == null) continue;
            var d:Object = GwaiTerminalTactics.definition(held,catalog);
            if(d == null || !GwaiTerminalTactics.closureSafe(Number(d.id),catalog) || (int(d.types) & (1 << GwaiTerminalTactics.ROWS.indexOf(action.row))) == 0 ||
               action.id !== "play:" + action.instance_id + ":" + action.row) continue;
            var lower:Number = GwaiTerminalTactics.unitLowerBound(view,players,seat,String(action.row),d);
            if(lower > 0 && Number(view.scores[seat]) + lower > Number(view.scores[other]))
               return {action:action,source:"positive-unit-closure"};
         }
         // Exact 1-to-3 card deterministic match-winning closure (Weather, Clear, Horn, Scorch, Bond, Morale combos)
         return exactMultiStepClosure(view,players,seat,other,legal,catalog,hand,profile);
      }
      catch(error:Error) { return null; }
      return null;
   }
}
