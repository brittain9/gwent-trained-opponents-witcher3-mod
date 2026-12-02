internal class GwaiTransformer
{
      private static const ROWS:Array = ["melee","ranged","siege"];
      private static const ROW_MASKS:Array = [1,2,4];
      private static const MAX_ENTITIES:int = 128;
      private static const MAX_BOARD_ENTITIES:int = 100;
      private static const MAX_HIST_ENTITIES:int = 28;
      private static const ENTITY_FEAT_DIM:int = 24;
      private static const GLOBAL_FEAT_DIM:int = 64;
      private static const MAX_ACTIONS:int = 64;
      private static const ACTION_FEAT_DIM:int = 24;

      private static const ZONE_OWN_HAND:int = 1;
      private static const ZONE_OWN_MELEE:int = 2;
      private static const ZONE_OWN_RANGED:int = 3;
      private static const ZONE_OWN_SIEGE:int = 4;
      private static const ZONE_OPP_MELEE:int = 5;
      private static const ZONE_OPP_RANGED:int = 6;
      private static const ZONE_OPP_SIEGE:int = 7;
      private static const ZONE_OWN_GRAVE:int = 8;
      private static const ZONE_OPP_GRAVE:int = 9;
      private static const ZONE_WEATHER:int = 10;
      private static const ZONE_OWN_LEADER:int = 11;
      private static const ZONE_OPP_LEADER:int = 12;
      private static const ZONE_OWN_MOD_MELEE:int = 13;
      private static const ZONE_OWN_MOD_RANGED:int = 14;
      private static const ZONE_OWN_MOD_SIEGE:int = 15;
      private static const ZONE_OPP_MOD_MELEE:int = 16;
      private static const ZONE_OPP_MOD_RANGED:int = 17;
      private static const ZONE_OPP_MOD_SIEGE:int = 18;
      private static const ZONE_OWN_REM_DECK:int = 19;
      private static const ZONE_OPP_KNOWN_HAND:int = 20;
      private static const ZONE_HIST_OWN_PLAY:int = 21;
      private static const ZONE_HIST_OPP_PLAY:int = 22;
      private static const ZONE_HIST_EVENT:int = 23;

      private static var _vocabCache:Object = null;
      private static var _vocabKey:String = "";

      public function GwaiTransformer()
      {
         super();
      }

      public static function ownedActionUniforms(seed:Object) : Array
      {
         var state:uint = uint(seed) >>> 0;
         if(state == 0) state = 2463534242;
         var uniforms:Array = [];
         for(var i:int = 0; i < 2; i++)
         {
            state ^= state << 13;
            state ^= state >>> 17;
            state ^= state << 5;
            uniforms.push(Number(state >>> 0) / 4294967296.0);
         }
         return uniforms;
      }

      private static function buildVocab(cardIds:Array) : Object
      {
         var key:String = String(cardIds.length) + ":" + String(cardIds[0]) + ":" + String(cardIds[cardIds.length - 1]);
         if(_vocabCache != null && _vocabKey == key) return _vocabCache;
         var map:Object = {};
         for(var i:int = 0; i < cardIds.length; i++)
         {
            map[String(cardIds[i])] = i + 1;
         }
         _vocabCache = map;
         _vocabKey = key;
         return map;
      }

      private static function isKnownEffectId(eff:int) : Boolean
      {
         return eff == 0 || (eff >= 7 && eff <= 44 && eff != 28);
      }

      private static function isCompatibleModCard(card:Object) : Boolean
      {
         if(card == null) return false;
         if(typeof card.power != "number" || !isFinite(Number(card.power))) return false;
         if(card.types == null) return false;
         if(card.effects != null)
         {
            if(!(card.effects is Array)) return false;
            var effs:Array = card.effects as Array;
            for(var i:int = 0; i < effs.length; i++)
            {
               if(!isKnownEffectId(int(effs[i]))) return false;
            }
         }
         return true;
      }

      public static function unknownCards(observation:Object, cardIds:Array) : Array
      {
         var vocab:Object = buildVocab(cardIds);
         var seen:Object = {};
         var unknown:Array = [];
         if(observation == null) return unknown;
         collectUnknown(observation.hand,vocab,seen,unknown,false);
         collectUnknown(observation.weather,vocab,seen,unknown,false);
         if(observation.players is Array)
         {
            for(var i:int = 0; i < observation.players.length; i++)
            {
               var p:Object = observation.players[i];
               if(p == null) continue;
               if(p.leader != null) checkCardUnknown(p.leader,vocab,seen,unknown,false);
               collectUnknown(p.graveyard,vocab,seen,unknown,false);
               if(p.rows != null)
               {
                  for(var r:int = 0; r < 3; r++)
                  {
                     var rowObj:Object = p.rows[ROWS[r]];
                     if(rowObj != null) collectUnknown(rowObj.cards,vocab,seen,unknown,false);
                  }
               }
               if(p.modifiers != null)
               {
                  for(r = 0; r < 3; r++)
                  {
                     if(p.modifiers[ROWS[r]] != null) checkCardUnknown(p.modifiers[ROWS[r]],vocab,seen,unknown,false);
                  }
               }
            }
         }
         return unknown;
      }

      // Mod-compatibility check: custom cards using standard Witcher 3 effects are
      // supported natively via live features (vid=0); only alien custom effects fall back.
      public static function unsupportedCards(observation:Object, cardIds:Array) : Array
      {
         var vocab:Object = buildVocab(cardIds);
         var seen:Object = {};
         var bad:Array = [];
         if(observation == null) return bad;
         collectUnknown(observation.hand,vocab,seen,bad,true);
         collectUnknown(observation.weather,vocab,seen,bad,true);
         if(observation.players is Array)
         {
            for(var i:int = 0; i < observation.players.length; i++)
            {
               var p:Object = observation.players[i];
               if(p == null) continue;
               if(p.leader != null) checkCardUnknown(p.leader,vocab,seen,bad,true);
               collectUnknown(p.graveyard,vocab,seen,bad,true);
               if(p.rows != null)
               {
                  for(var r:int = 0; r < 3; r++)
                  {
                     var rowObj:Object = p.rows[ROWS[r]];
                     if(rowObj != null) collectUnknown(rowObj.cards,vocab,seen,bad,true);
                  }
               }
               if(p.modifiers != null)
               {
                  for(r = 0; r < 3; r++)
                  {
                     if(p.modifiers[ROWS[r]] != null) checkCardUnknown(p.modifiers[ROWS[r]],vocab,seen,bad,true);
                  }
               }
            }
         }
         return bad;
      }

      private static function collectUnknown(list:Object, vocab:Object, seen:Object, out:Array, allowModCompat:Boolean) : void
      {
         if(!(list is Array)) return;
         for(var i:int = 0; i < list.length; i++) checkCardUnknown(list[i],vocab,seen,out,allowModCompat);
      }

      private static function checkCardUnknown(card:Object, vocab:Object, seen:Object, out:Array, allowModCompat:Boolean) : void
      {
         if(card == null) return;
         var tid:String = String(card.template_id);
         if(vocab.hasOwnProperty(tid))
         {
            if(allowModCompat && card.effects is Array)
            {
               var ce:Array = card.effects as Array;
               for(var j:int = 0; j < ce.length; j++)
               {
                  if(!isKnownEffectId(int(ce[j])))
                  {
                     if(!seen.hasOwnProperty(tid))
                     {
                        seen[tid] = true;
                        out.push(int(card.template_id));
                     }
                     return;
                  }
               }
            }
            return;
         }
         if(allowModCompat && isCompatibleModCard(card)) return;
         if(!seen.hasOwnProperty(tid))
         {
            seen[tid] = true;
            out.push(int(card.template_id));
         }
      }

      private static function hasEffect(effects:Array, eff:int) : Boolean
      {
         if(effects == null) return false;
         for(var i:int = 0; i < effects.length; i++)
         {
            if(int(effects[i]) == eff) return true;
         }
         return false;
      }

      private static function hasHornDef(effects:Array) : Boolean
      {
         return hasEffect(effects,27) || hasEffect(effects,18) || hasEffect(effects,19) || hasEffect(effects,20);
      }

      private static function isScorchDef(types:int, effects:Array) : Boolean
      {
         return (types == 2048 && hasEffect(effects,29)) ||
            hasEffect(effects,29) || hasEffect(effects,7) || hasEffect(effects,39) || hasEffect(effects,21);
      }

      private static function liveTypeMask(typesObj:Object, effects:Array, fallbackTypes:int) : int
      {
         if(typesObj == null) return fallbackTypes;
         if(typeof typesObj == "number") return int(typesObj);
         var mask:int = 0;
         if(Boolean(typesObj.melee)) mask |= 1;
         if(Boolean(typesObj.ranged)) mask |= 2;
         if(Boolean(typesObj.siege)) mask |= 4;
         if(Boolean(typesObj.creature)) mask |= 8;
         if(Boolean(typesObj.weather)) mask |= 16;
         if(Boolean(typesObj.rowModifier)) mask |= 64;
         if(Boolean(typesObj.hero)) mask |= 128;
         if(Boolean(typesObj.spy)) mask |= 256;
         // Preserve non-exposed special bits (Decoy 32|512, Global Scorch 2048)
         if(mask == 0 && hasEffect(effects,26)) mask = 32 | 512;
         else if(mask == 0 && hasEffect(effects,29)) mask = 2048;
         else if(fallbackTypes != 0 && (fallbackTypes & 4095) != 0)
         {
            mask |= (fallbackTypes & (32 | 512 | 1024 | 2048));
         }
         return mask;
      }

      private static function registerLiveCard(card:Object, vocab:Object, data:Object, liveDefs:Object) : Object
      {
         if(card == null) return null;
         var tid:int = int(card.template_id);
         var key:String = String(tid);
         var vid:int = vocab.hasOwnProperty(key) ? int(vocab[key]) : 0;
         var catPow:int = vid > 0 ? int(data.CARD_POWER[vid - 1]) : 0;
         var catTypes:int = vid > 0 ? int(data.CARD_TYPES[vid - 1]) : 0;
         var catEffs:Array = vid > 0 ? (data.CARD_EFFECTS[vid - 1] as Array) : [];
         var catSums:Array = vid > 0 ? (data.CARD_SUMMONS[vid - 1] as Array) : [];

         var effs:Array = (card.effects is Array) ? (card.effects as Array) : catEffs;
         var pow:int = (card.power != null && typeof card.power == "number") ? int(card.power) : catPow;
         var types:int = (card.types != null) ? liveTypeMask(card.types,effs,catTypes) : catTypes;
         var sums:Array = (card.summons is Array) ? (card.summons as Array) : catSums;
         var def:Object = {
            id:tid,
            vid:vid,
            power:pow,
            types:types,
            effects:effs,
            summons:sums
         };
         liveDefs[key] = def;
         return def;
      }

      private static function resolveCardDef(tid:int, vocab:Object, data:Object, liveDefs:Object) : Object
      {
         var key:String = String(tid);
         if(liveDefs != null && liveDefs.hasOwnProperty(key)) return liveDefs[key];
         var vid:int = vocab.hasOwnProperty(key) ? int(vocab[key]) : 0;
         if(vid <= 0) return null;
         var idx:int = vid - 1;
         return {
            id:int(data.CARD_IDS[idx]),
            vid:vid,
            power:int(data.CARD_POWER[idx]),
            types:int(data.CARD_TYPES[idx]),
            effects:data.CARD_EFFECTS[idx] as Array,
            summons:data.CARD_SUMMONS[idx] as Array
         };
      }

      private static function fillCardFeats(
         feats:Vector.<Number>,
         baseOff:int,
         power:int,
         types:int,
         effects:Array,
         liveScore:Number,
         copyCount:Number,
         isScorchTarget:Boolean,
         isRowWeathered:Boolean,
         isRowHorned:Boolean
      ) : void
      {
         var base:Number = Number(power);
         var isClear:Boolean = hasEffect(effects,30);
         var isScorch:Boolean = isScorchDef(types,effects);
         var isOtherSpec:Boolean = hasEffect(effects,42) || hasEffect(effects,41) || hasEffect(effects,40);
         feats[baseOff + 0] = base / 15.0;
         feats[baseOff + 1] = liveScore / 30.0;
         feats[baseOff + 2] = (liveScore - base) / 15.0;
         feats[baseOff + 3] = copyCount / 4.0;
         feats[baseOff + 4] = (types & 8) != 0 ? 1.0 : 0.0;
         feats[baseOff + 5] = (types & 128) != 0 ? 1.0 : 0.0;
         feats[baseOff + 6] = (types & 256) != 0 ? 1.0 : 0.0;
         feats[baseOff + 7] = hasEffect(effects,33) ? 1.0 : 0.0;
         feats[baseOff + 8] = (types == (32 | 512) && hasEffect(effects,26)) ? 1.0 : 0.0;
         feats[baseOff + 9] = isScorch ? 1.0 : 0.0;
         feats[baseOff + 10] = hasEffect(effects,35) ? 1.0 : 0.0;
         feats[baseOff + 11] = hasEffect(effects,31) ? 1.0 : 0.0;
         feats[baseOff + 12] = hasEffect(effects,32) ? 1.0 : 0.0;
         feats[baseOff + 13] = hasHornDef(effects) ? 1.0 : 0.0;
         feats[baseOff + 14] = hasEffect(effects,36) ? 1.0 : 0.0;
         feats[baseOff + 15] = ((types & 16) != 0 && !isClear) ? 1.0 : 0.0;
         feats[baseOff + 16] = isClear ? 1.0 : 0.0;
         feats[baseOff + 17] = isOtherSpec ? 1.0 : 0.0;
         feats[baseOff + 18] = (types & 1) != 0 ? 1.0 : 0.0;
         feats[baseOff + 19] = (types & 2) != 0 ? 1.0 : 0.0;
         feats[baseOff + 20] = (types & 4) != 0 ? 1.0 : 0.0;
         feats[baseOff + 21] = isScorchTarget ? 1.0 : 0.0;
         feats[baseOff + 22] = isRowWeathered ? 1.0 : 0.0;
         feats[baseOff + 23] = isRowHorned ? 1.0 : 0.0;
      }

      private static function sortNumericKeys(map:Object) : Array
      {
         var keys:Array = [];
         for(var k:String in map) keys.push(int(k));
         keys.sort(Array.NUMERIC);
         return keys;
      }

      private static function clamp(x:Number, lo:Number, hi:Number) : Number
      {
         if(x < lo) return lo;
         if(x > hi) return hi;
         return x;
      }

      private static function actionKindId(kind:String) : int
      {
         if(kind == "pass") return 0;
         if(kind == "play") return 1;
         if(kind == "leader") return 2;
         if(kind == "mulligan") return 3;
         if(kind == "decline_mulligan") return 4;
         if(kind == "choice") return 5;
         return 0;
      }

      private static function rowIdFromName(row:Object) : int
      {
         if(row == "melee") return 1;
         if(row == "ranged") return 2;
         if(row == "siege") return 3;
         return 0;
      }

      private static function pendingIndex(pending:Object) : int
      {
         if(pending == null) return 0;
         var k:String = String(pending.kind != null ? pending.kind : pending.type);
         if(k == "mulligan") return 1;
         if(k == "nurse") return 2;
         if(k == "leader_resurrect") return 3;
         if(k == "leader_weather") return 4;
         if(k == "leader_discard" || k == "leader_bin") return 5;
         if(k == "leader_pick") return 6;
         if(k == "coin_toss") return 7;
         return 0;
      }

      private static function leaderEffectOf(playerObj:Object, vocab:Object, data:Object, liveDefs:Object) : int
      {
         if(playerObj == null || playerObj.leader == null) return -1;
         var def:Object = resolveCardDef(int(playerObj.leader.template_id),vocab,data,liveDefs);
         if(def == null) return -1;
         var effs:Array = def.effects as Array;
         if(effs == null || effs.length == 0) return -1;
         return int(effs[0]);
      }

      private static function leadersDisabled(ownP:Object, oppP:Object, vocab:Object, data:Object, liveDefs:Object) : Boolean
      {
         return leaderEffectOf(ownP,vocab,data,liveDefs) == 22 || leaderEffectOf(oppP,vocab,data,liveDefs) == 22;
      }

      private static function halfWeatherEnabled(pObj:Object, disabled:Boolean, vocab:Object, data:Object, liveDefs:Object) : Boolean
      {
         return !disabled && leaderEffectOf(pObj,vocab,data,liveDefs) == 43;
      }

      private static function doubleSpyEnabled(ownP:Object, oppP:Object, disabled:Boolean, vocab:Object, data:Object, liveDefs:Object) : Boolean
      {
         return !disabled && (leaderEffectOf(ownP,vocab,data,liveDefs) == 38 || leaderEffectOf(oppP,vocab,data,liveDefs) == 38);
      }

      private static function simUnitPower(
         rowCards:Array,
         idx:int,
         weathered:Boolean,
         modHorn:Boolean,
         halfW:Boolean,
         dblSpy:Boolean,
         vocab:Object,
         data:Object,
         liveDefs:Object
      ) : int
      {
         var tid:int = int(rowCards[idx]);
         var def:Object = resolveCardDef(tid,vocab,data,liveDefs);
         if(def == null) return 0;
         var types:int = int(def.types);
         if((types & 8) == 0) return 0;
         var base:int = int(def.power);
         if((types & 128) != 0) return base;

         var wp:int = base;
         if(weathered)
         {
            wp = halfW ? int(Math.floor(base / 2)) : (base < 1 ? base : 1);
         }
         var sp:int = ((types & 256) != 0 && dblSpy) ? wp * 2 : wp;

         var morale:int = 0;
         var bonds:int = 0;
         var unitHorn:Boolean = false;
         var selfEffs:Array = def.effects as Array;
         var selfSummons:Array = def.summons as Array;
         var selfHasBond:Boolean = hasEffect(selfEffs,35);

         for(var j:int = 0; j < rowCards.length; j++)
         {
            if(j == idx) continue;
            var otid:int = int(rowCards[j]);
            var odef:Object = resolveCardDef(otid,vocab,data,liveDefs);
            if(odef == null) continue;
            var oeffs:Array = odef.effects as Array;
            if(hasEffect(oeffs,32)) morale++;
            if(hasHornDef(oeffs)) unitHorn = true;
            if(j < idx)
            {
               if(selfHasBond && selfSummons != null && selfSummons.indexOf(otid) >= 0) bonds++;
            }
            else
            {
               var osum:Array = odef.summons as Array;
               if(hasEffect(oeffs,35) && osum != null && osum.indexOf(tid) >= 0) bonds++;
            }
         }
         var beforeHorn:int = sp + sp * bonds + morale;
         return (modHorn || unitHorn) ? beforeHorn * 2 : beforeHorn;
      }

      private static function simRowScore(
         rowCards:Array,
         weathered:Boolean,
         modHorn:Boolean,
         halfW:Boolean,
         dblSpy:Boolean,
         vocab:Object,
         data:Object,
         liveDefs:Object
      ) : int
      {
         var total:int = 0;
         for(var i:int = 0; i < rowCards.length; i++)
         {
            total += simUnitPower(rowCards,i,weathered,modHorn,halfW,dblSpy,vocab,data,liveDefs);
         }
         return total;
      }

      private static function simRowScorch(
         rowCards:Array,
         weathered:Boolean,
         modHorn:Boolean,
         halfW:Boolean,
         dblSpy:Boolean,
         vocab:Object,
         data:Object,
         liveDefs:Object
      ) : void
      {
         if(simRowScore(rowCards,weathered,modHorn,halfW,dblSpy,vocab,data,liveDefs) < 10) return;
         var powers:Array = [];
         var maxP:int = 0;
         for(var i:int = 0; i < rowCards.length; i++)
         {
            var def:Object = resolveCardDef(int(rowCards[i]),vocab,data,liveDefs);
            var types:int = def != null ? int(def.types) : 0;
            if((types & 8) != 0 && (types & 128) == 0)
            {
               var p:int = simUnitPower(rowCards,i,weathered,modHorn,halfW,dblSpy,vocab,data,liveDefs);
               powers.push(p);
               if(p > maxP) maxP = p;
            }
            else
            {
               powers.push(-1);
            }
         }
         if(maxP <= 0) return;
         for(i = rowCards.length - 1; i >= 0; i--)
         {
            if(int(powers[i]) == maxP) rowCards.splice(i,1);
         }
      }

      private static function simGlobalScorch(
         ownRows:Array,
         oppRows:Array,
         wFlags:Array,
         ownModH:Array,
         oppModH:Array,
         ownHalfW:Boolean,
         oppHalfW:Boolean,
         dblSpy:Boolean,
         vocab:Object,
         data:Object,
         liveDefs:Object
      ) : void
      {
         var maxP:int = 0;
         var ownPow:Array = [[],[],[]];
         var oppPow:Array = [[],[],[]];
         for(var r:int = 0; r < 3; r++)
         {
            var rc:Array = ownRows[r] as Array;
            for(var i:int = 0; i < rc.length; i++)
            {
               var def:Object = resolveCardDef(int(rc[i]),vocab,data,liveDefs);
               var types:int = def != null ? int(def.types) : 0;
               if((types & 8) != 0 && (types & 128) == 0)
               {
                  var p:int = simUnitPower(rc,i,Boolean(wFlags[r]),Boolean(ownModH[r]),ownHalfW,dblSpy,vocab,data,liveDefs);
                  (ownPow[r] as Array).push(p);
                  if(p > maxP) maxP = p;
               }
               else (ownPow[r] as Array).push(-1);
            }
            rc = oppRows[r] as Array;
            for(i = 0; i < rc.length; i++)
            {
               def = resolveCardDef(int(rc[i]),vocab,data,liveDefs);
               types = def != null ? int(def.types) : 0;
               if((types & 8) != 0 && (types & 128) == 0)
               {
                  p = simUnitPower(rc,i,Boolean(wFlags[r]),Boolean(oppModH[r]),oppHalfW,dblSpy,vocab,data,liveDefs);
                  (oppPow[r] as Array).push(p);
                  if(p > maxP) maxP = p;
               }
               else (oppPow[r] as Array).push(-1);
            }
         }
         if(maxP <= 0) return;
         for(r = 0; r < 3; r++)
         {
            rc = ownRows[r] as Array;
            var pa:Array = ownPow[r] as Array;
            for(i = rc.length - 1; i >= 0; i--) if(int(pa[i]) == maxP) rc.splice(i,1);
            rc = oppRows[r] as Array;
            pa = oppPow[r] as Array;
            for(i = rc.length - 1; i >= 0; i--) if(int(pa[i]) == maxP) rc.splice(i,1);
         }
      }

      private static function supportedDeltaPlay(types:int, effects:Array) : Boolean
      {
         if((types & 16) != 0) return true;
         if(types == 2048 && hasEffect(effects,29)) return true;
         if((types & 64) != 0) return hasHornDef(effects) && !hasEffect(effects,41);
         if((types & 8) != 0 && (types & 256) == 0)
         {
            if(effects != null)
            {
               for(var i:int = 0; i < effects.length; i++)
               {
                  var e:int = int(effects[i]);
                  if(e != 0 && e != 27 && e != 32 && e != 35 && e != 29 && e != 7 && e != 39 && e != 21 && e != 40)
                     return false;
               }
            }
            return true;
         }
         return false;
      }

      private static function projectActionDelta(
         action:Object,
         cardDef:Object,
         ownRowsBase:Array,
         oppRowsBase:Array,
         wFlagsBase:Array,
         ownModHBase:Array,
         oppModHBase:Array,
         ownHalfW:Boolean,
         oppHalfW:Boolean,
         dblSpy:Boolean,
         beforeOwn:int,
         beforeOpp:int,
         pendingNull:Boolean,
         vocab:Object,
         data:Object,
         liveDefs:Object
      ) : Array
      {
         if(!pendingNull) return null;
         if(action.kind == "pass") return [0,0];
         if(action.kind != "play" || action.target_instance_id != null || cardDef == null) return null;
         var types:int = int(cardDef.types);
         var effs:Array = cardDef.effects as Array;
         if(!supportedDeltaPlay(types,effs)) return null;

         var ownRows:Array = [(ownRowsBase[0] as Array).concat(),(ownRowsBase[1] as Array).concat(),(ownRowsBase[2] as Array).concat()];
         var oppRows:Array = [(oppRowsBase[0] as Array).concat(),(oppRowsBase[1] as Array).concat(),(oppRowsBase[2] as Array).concat()];
         var wFlags:Array = [Boolean(wFlagsBase[0]),Boolean(wFlagsBase[1]),Boolean(wFlagsBase[2])];
         var ownModH:Array = [Boolean(ownModHBase[0]),Boolean(ownModHBase[1]),Boolean(ownModHBase[2])];
         var oppModH:Array = [Boolean(oppModHBase[0]),Boolean(oppModHBase[1]),Boolean(oppModHBase[2])];

         var rid:int = rowIdFromName(action.row);
         if((types & 16) != 0)
         {
            if(hasEffect(effs,30))
            {
               wFlags[0] = false; wFlags[1] = false; wFlags[2] = false;
            }
            else
            {
               if(hasEffect(effs,23)) wFlags[0] = true;
               if(hasEffect(effs,24)) wFlags[1] = true;
               if(hasEffect(effs,25)) wFlags[2] = true;
            }
         }
         else if(types == 2048 && hasEffect(effs,29))
         {
            simGlobalScorch(ownRows,oppRows,wFlags,ownModH,oppModH,ownHalfW,oppHalfW,dblSpy,vocab,data,liveDefs);
         }
         else if((types & 64) != 0)
         {
            if(rid < 1 || rid > 3 || ownModH[rid - 1]) return null;
            ownModH[rid - 1] = true;
         }
         else if((types & 8) != 0)
         {
            if(rid < 1 || rid > 3) return null;
            (ownRows[rid - 1] as Array).push(int(cardDef.id));
            if(hasEffect(effs,29))
            {
               simGlobalScorch(ownRows,oppRows,wFlags,ownModH,oppModH,ownHalfW,oppHalfW,dblSpy,vocab,data,liveDefs);
            }
            if(hasEffect(effs,7)) simRowScorch(oppRows[0] as Array,Boolean(wFlags[0]),Boolean(oppModH[0]),oppHalfW,dblSpy,vocab,data,liveDefs);
            if(hasEffect(effs,39)) simRowScorch(oppRows[1] as Array,Boolean(wFlags[1]),Boolean(oppModH[1]),oppHalfW,dblSpy,vocab,data,liveDefs);
            if(hasEffect(effs,21)) simRowScorch(oppRows[2] as Array,Boolean(wFlags[2]),Boolean(oppModH[2]),oppHalfW,dblSpy,vocab,data,liveDefs);
         }
         else return null;

         var afterOwn:int = 0;
         var afterOpp:int = 0;
         for(var r:int = 0; r < 3; r++)
         {
            afterOwn += simRowScore(ownRows[r] as Array,Boolean(wFlags[r]),Boolean(ownModH[r]),ownHalfW,dblSpy,vocab,data,liveDefs);
            afterOpp += simRowScore(oppRows[r] as Array,Boolean(wFlags[r]),Boolean(oppModH[r]),oppHalfW,dblSpy,vocab,data,liveDefs);
         }
         return [afterOwn - beforeOwn, afterOpp - beforeOpp];
      }

      private static function gelu(x:Number) : Number
      {
         if(x <= -4.5) return 0.0;
         if(x >= 4.5) return x;
         var ax:Number = x * 0.7071067811865475;
         var z:Number = ax < 0.0 ? -ax : ax;
         var p:Number = 1.0 + z * (0.278393 + z * (0.230389 + z * (0.000972 + z * 0.078108)));
         p *= p;
         var y:Number = 1.0 - 1.0 / (p * p);
         return ax < 0.0 ? 0.5 * x * (1.0 - y) : 0.5 * x * (1.0 + y);
      }

      private static function layerNormVec(
         src:Vector.<Number>, srcOff:int,
         dst:Vector.<Number>, dstOff:int,
         weights:Vector.<Number>, wOff:int, bOff:int,
         dim:int
      ) : void
      {
         var mean:Number = 0.0;
         var end4:int = dim & ~3;
         var i:int = 0;
         var si:int = srcOff;
         while(i < end4)
         {
            mean += src[si] + src[si + 1] + src[si + 2] + src[si + 3];
            i += 4;
            si += 4;
         }
         while(i < dim)
         {
            mean += src[si];
            i++;
            si++;
         }
         mean /= Number(dim);
         var vsum:Number = 0.0;
         i = 0;
         si = srcOff;
         var d0:Number;
         var d1:Number;
         var d2:Number;
         var d3:Number;
         while(i < end4)
         {
            d0 = src[si] - mean;
            d1 = src[si + 1] - mean;
            d2 = src[si + 2] - mean;
            d3 = src[si + 3] - mean;
            vsum += d0 * d0 + d1 * d1 + d2 * d2 + d3 * d3;
            i += 4;
            si += 4;
         }
         while(i < dim)
         {
            d0 = src[si] - mean;
            vsum += d0 * d0;
            i++;
            si++;
         }
         var invStd:Number = 1.0 / Math.sqrt(vsum / Number(dim) + 1e-5);
         i = 0;
         si = srcOff;
         var di:int = dstOff;
         var wi:int = wOff;
         var bi:int = bOff;
         while(i < end4)
         {
            dst[di] = (src[si] - mean) * invStd * weights[wi] + weights[bi];
            dst[di + 1] = (src[si + 1] - mean) * invStd * weights[wi + 1] + weights[bi + 1];
            dst[di + 2] = (src[si + 2] - mean) * invStd * weights[wi + 2] + weights[bi + 2];
            dst[di + 3] = (src[si + 3] - mean) * invStd * weights[wi + 3] + weights[bi + 3];
            i += 4;
            si += 4;
            di += 4;
            wi += 4;
            bi += 4;
         }
         while(i < dim)
         {
            dst[di] = (src[si] - mean) * invStd * weights[wi] + weights[bi];
            i++;
            si++;
            di++;
            wi++;
            bi++;
         }
      }

      private static function linearVec(
         src:Vector.<Number>, srcOff:int,
         dst:Vector.<Number>, dstOff:int,
         weights:Vector.<Number>, wOff:int, bOff:int,
         inDim:int, outDim:int,
         applyGelu:Boolean
      ) : void
      {
         var w:Vector.<Number> = weights;
         var s:Vector.<Number> = src;
         var oEnd4:int = outDim & ~3;
         var kEnd8:int = inDim & ~7;
         var o:int = 0;
         var k:int;
         var sIdx:int;
         var w0:int;
         var w1:int;
         var w2:int;
         var w3:int;
         var sum0:Number;
         var sum1:Number;
         var sum2:Number;
         var sum3:Number;
         var x0:Number;
         var x1:Number;
         var x2:Number;
         var x3:Number;
         var x4:Number;
         var x5:Number;
         var x6:Number;
         var x7:Number;
         var rowBase:int = wOff;
         var stride4:int = inDim * 4;
         while(o < oEnd4)
         {
            sum0 = w[bOff + o];
            sum1 = w[bOff + o + 1];
            sum2 = w[bOff + o + 2];
            sum3 = w[bOff + o + 3];
            w0 = rowBase;
            w1 = w0 + inDim;
            w2 = w1 + inDim;
            w3 = w2 + inDim;
            sIdx = srcOff;
            k = 0;
            while(k < kEnd8)
            {
               x0 = s[sIdx];
               x1 = s[sIdx + 1];
               x2 = s[sIdx + 2];
               x3 = s[sIdx + 3];
               x4 = s[sIdx + 4];
               x5 = s[sIdx + 5];
               x6 = s[sIdx + 6];
               x7 = s[sIdx + 7];
               sum0 += x0 * w[w0] + x1 * w[w0 + 1] + x2 * w[w0 + 2] + x3 * w[w0 + 3]
                     + x4 * w[w0 + 4] + x5 * w[w0 + 5] + x6 * w[w0 + 6] + x7 * w[w0 + 7];
               sum1 += x0 * w[w1] + x1 * w[w1 + 1] + x2 * w[w1 + 2] + x3 * w[w1 + 3]
                     + x4 * w[w1 + 4] + x5 * w[w1 + 5] + x6 * w[w1 + 6] + x7 * w[w1 + 7];
               sum2 += x0 * w[w2] + x1 * w[w2 + 1] + x2 * w[w2 + 2] + x3 * w[w2 + 3]
                     + x4 * w[w2 + 4] + x5 * w[w2 + 5] + x6 * w[w2 + 6] + x7 * w[w2 + 7];
               sum3 += x0 * w[w3] + x1 * w[w3 + 1] + x2 * w[w3 + 2] + x3 * w[w3 + 3]
                     + x4 * w[w3 + 4] + x5 * w[w3 + 5] + x6 * w[w3 + 6] + x7 * w[w3 + 7];
               k += 8;
               sIdx += 8;
               w0 += 8;
               w1 += 8;
               w2 += 8;
               w3 += 8;
            }
            while(k < inDim)
            {
               x0 = s[sIdx];
               sum0 += x0 * w[w0];
               sum1 += x0 * w[w1];
               sum2 += x0 * w[w2];
               sum3 += x0 * w[w3];
               k++;
               sIdx++;
               w0++;
               w1++;
               w2++;
               w3++;
            }
            if(applyGelu)
            {
               dst[dstOff + o] = gelu(sum0);
               dst[dstOff + o + 1] = gelu(sum1);
               dst[dstOff + o + 2] = gelu(sum2);
               dst[dstOff + o + 3] = gelu(sum3);
            }
            else
            {
               dst[dstOff + o] = sum0;
               dst[dstOff + o + 1] = sum1;
               dst[dstOff + o + 2] = sum2;
               dst[dstOff + o + 3] = sum3;
            }
            o += 4;
            rowBase += stride4;
         }
         while(o < outDim)
         {
            sum0 = w[bOff + o];
            sIdx = srcOff;
            w0 = rowBase;
            k = 0;
            while(k < kEnd8)
            {
               sum0 += s[sIdx] * w[w0]
                     + s[sIdx + 1] * w[w0 + 1]
                     + s[sIdx + 2] * w[w0 + 2]
                     + s[sIdx + 3] * w[w0 + 3]
                     + s[sIdx + 4] * w[w0 + 4]
                     + s[sIdx + 5] * w[w0 + 5]
                     + s[sIdx + 6] * w[w0 + 6]
                     + s[sIdx + 7] * w[w0 + 7];
               k += 8;
               sIdx += 8;
               w0 += 8;
            }
            while(k < inDim)
            {
               sum0 += s[sIdx] * w[w0];
               k++;
               sIdx++;
               w0++;
            }
            dst[dstOff + o] = applyGelu ? gelu(sum0) : sum0;
            o++;
            rowBase += inDim;
         }
      }

      private static function linearVecAdd(
         src:Vector.<Number>, srcOff:int,
         dst:Vector.<Number>, dstOff:int,
         weights:Vector.<Number>, wOff:int, bOff:int,
         inDim:int, outDim:int
      ) : void
      {
         var w:Vector.<Number> = weights;
         var s:Vector.<Number> = src;
         var oEnd4:int = outDim & ~3;
         var kEnd8:int = inDim & ~7;
         var o:int = 0;
         var k:int;
         var sIdx:int;
         var w0:int;
         var w1:int;
         var w2:int;
         var w3:int;
         var sum0:Number;
         var sum1:Number;
         var sum2:Number;
         var sum3:Number;
         var x0:Number;
         var x1:Number;
         var x2:Number;
         var x3:Number;
         var x4:Number;
         var x5:Number;
         var x6:Number;
         var x7:Number;
         var rowBase:int = wOff;
         var stride4:int = inDim * 4;
         while(o < oEnd4)
         {
            sum0 = w[bOff + o];
            sum1 = w[bOff + o + 1];
            sum2 = w[bOff + o + 2];
            sum3 = w[bOff + o + 3];
            w0 = rowBase;
            w1 = w0 + inDim;
            w2 = w1 + inDim;
            w3 = w2 + inDim;
            sIdx = srcOff;
            k = 0;
            while(k < kEnd8)
            {
               x0 = s[sIdx];
               x1 = s[sIdx + 1];
               x2 = s[sIdx + 2];
               x3 = s[sIdx + 3];
               x4 = s[sIdx + 4];
               x5 = s[sIdx + 5];
               x6 = s[sIdx + 6];
               x7 = s[sIdx + 7];
               sum0 += x0 * w[w0] + x1 * w[w0 + 1] + x2 * w[w0 + 2] + x3 * w[w0 + 3]
                     + x4 * w[w0 + 4] + x5 * w[w0 + 5] + x6 * w[w0 + 6] + x7 * w[w0 + 7];
               sum1 += x0 * w[w1] + x1 * w[w1 + 1] + x2 * w[w1 + 2] + x3 * w[w1 + 3]
                     + x4 * w[w1 + 4] + x5 * w[w1 + 5] + x6 * w[w1 + 6] + x7 * w[w1 + 7];
               sum2 += x0 * w[w2] + x1 * w[w2 + 1] + x2 * w[w2 + 2] + x3 * w[w2 + 3]
                     + x4 * w[w2 + 4] + x5 * w[w2 + 5] + x6 * w[w2 + 6] + x7 * w[w2 + 7];
               sum3 += x0 * w[w3] + x1 * w[w3 + 1] + x2 * w[w3 + 2] + x3 * w[w3 + 3]
                     + x4 * w[w3 + 4] + x5 * w[w3 + 5] + x6 * w[w3 + 6] + x7 * w[w3 + 7];
               k += 8;
               sIdx += 8;
               w0 += 8;
               w1 += 8;
               w2 += 8;
               w3 += 8;
            }
            while(k < inDim)
            {
               x0 = s[sIdx];
               sum0 += x0 * w[w0];
               sum1 += x0 * w[w1];
               sum2 += x0 * w[w2];
               sum3 += x0 * w[w3];
               k++;
               sIdx++;
               w0++;
               w1++;
               w2++;
               w3++;
            }
            dst[dstOff + o] += sum0;
            dst[dstOff + o + 1] += sum1;
            dst[dstOff + o + 2] += sum2;
            dst[dstOff + o + 3] += sum3;
            o += 4;
            rowBase += stride4;
         }
         while(o < outDim)
         {
            sum0 = w[bOff + o];
            sIdx = srcOff;
            w0 = rowBase;
            k = 0;
            while(k < kEnd8)
            {
               sum0 += s[sIdx] * w[w0]
                     + s[sIdx + 1] * w[w0 + 1]
                     + s[sIdx + 2] * w[w0 + 2]
                     + s[sIdx + 3] * w[w0 + 3]
                     + s[sIdx + 4] * w[w0 + 4]
                     + s[sIdx + 5] * w[w0 + 5]
                     + s[sIdx + 6] * w[w0 + 6]
                     + s[sIdx + 7] * w[w0 + 7];
               k += 8;
               sIdx += 8;
               w0 += 8;
            }
            while(k < inDim)
            {
               sum0 += s[sIdx] * w[w0];
               k++;
               sIdx++;
               w0++;
            }
            dst[dstOff + o] += sum0;
            o++;
            rowBase += inDim;
         }
      }

      // 4-token x 4-output register-tiled GEMM: 8 Vector reads per 16 MACs (0.5 reads/MAC).
      // mode: 0 = store, 1 = store with gelu, 2 = add residual into dst.
      private static function linearMat4(
         src:Vector.<Number>, srcOff:int, srcStride:int,
         dst:Vector.<Number>, dstOff:int, dstStride:int,
         weights:Vector.<Number>, wOff:int, bOff:int,
         inDim:int, outDim:int,
         mode:int
      ) : void
      {
         var w:Vector.<Number> = weights;
         var s:Vector.<Number> = src;
         var s0Base:int = srcOff;
         var s1Base:int = s0Base + srcStride;
         var s2Base:int = s1Base + srcStride;
         var s3Base:int = s2Base + srcStride;
         var d0Base:int = dstOff;
         var d1Base:int = d0Base + dstStride;
         var d2Base:int = d1Base + dstStride;
         var d3Base:int = d2Base + dstStride;
         var oEnd4:int = outDim & ~3;
         var kEnd2:int = inDim & ~1;
         var o:int = 0;
         var rowBase:int = wOff;
         var stride4:int = inDim * 4;
         var k:int;
         var s0:int; var s1:int; var s2:int; var s3:int;
         var w0:int; var w1:int; var w2:int; var w3:int;
         var a0:Number; var a1:Number; var a2:Number; var a3:Number;
         var b0:Number; var b1:Number; var b2:Number; var b3:Number;
         var c00:Number; var c01:Number; var c02:Number; var c03:Number;
         var c10:Number; var c11:Number; var c12:Number; var c13:Number;
         var c20:Number; var c21:Number; var c22:Number; var c23:Number;
         var c30:Number; var c31:Number; var c32:Number; var c33:Number;
         while(o < oEnd4)
         {
            b0 = w[bOff + o];
            b1 = w[bOff + o + 1];
            b2 = w[bOff + o + 2];
            b3 = w[bOff + o + 3];
            c00 = b0; c01 = b1; c02 = b2; c03 = b3;
            c10 = b0; c11 = b1; c12 = b2; c13 = b3;
            c20 = b0; c21 = b1; c22 = b2; c23 = b3;
            c30 = b0; c31 = b1; c32 = b2; c33 = b3;
            s0 = s0Base; s1 = s1Base; s2 = s2Base; s3 = s3Base;
            w0 = rowBase; w1 = w0 + inDim; w2 = w1 + inDim; w3 = w2 + inDim;
            k = 0;
            while(k < kEnd2)
            {
               a0 = s[s0]; a1 = s[s1]; a2 = s[s2]; a3 = s[s3];
               b0 = w[w0]; b1 = w[w1]; b2 = w[w2]; b3 = w[w3];
               c00 += a0 * b0; c01 += a0 * b1; c02 += a0 * b2; c03 += a0 * b3;
               c10 += a1 * b0; c11 += a1 * b1; c12 += a1 * b2; c13 += a1 * b3;
               c20 += a2 * b0; c21 += a2 * b1; c22 += a2 * b2; c23 += a2 * b3;
               c30 += a3 * b0; c31 += a3 * b1; c32 += a3 * b2; c33 += a3 * b3;
               a0 = s[s0 + 1]; a1 = s[s1 + 1]; a2 = s[s2 + 1]; a3 = s[s3 + 1];
               b0 = w[w0 + 1]; b1 = w[w1 + 1]; b2 = w[w2 + 1]; b3 = w[w3 + 1];
               c00 += a0 * b0; c01 += a0 * b1; c02 += a0 * b2; c03 += a0 * b3;
               c10 += a1 * b0; c11 += a1 * b1; c12 += a1 * b2; c13 += a1 * b3;
               c20 += a2 * b0; c21 += a2 * b1; c22 += a2 * b2; c23 += a2 * b3;
               c30 += a3 * b0; c31 += a3 * b1; c32 += a3 * b2; c33 += a3 * b3;
               k += 2;
               s0 += 2; s1 += 2; s2 += 2; s3 += 2;
               w0 += 2; w1 += 2; w2 += 2; w3 += 2;
            }
            while(k < inDim)
            {
               a0 = s[s0]; a1 = s[s1]; a2 = s[s2]; a3 = s[s3];
               b0 = w[w0]; b1 = w[w1]; b2 = w[w2]; b3 = w[w3];
               c00 += a0 * b0; c01 += a0 * b1; c02 += a0 * b2; c03 += a0 * b3;
               c10 += a1 * b0; c11 += a1 * b1; c12 += a1 * b2; c13 += a1 * b3;
               c20 += a2 * b0; c21 += a2 * b1; c22 += a2 * b2; c23 += a2 * b3;
               c30 += a3 * b0; c31 += a3 * b1; c32 += a3 * b2; c33 += a3 * b3;
               k++;
               s0++; s1++; s2++; s3++;
               w0++; w1++; w2++; w3++;
            }
            if(mode == 2)
            {
               dst[d0Base + o] += c00; dst[d0Base + o + 1] += c01; dst[d0Base + o + 2] += c02; dst[d0Base + o + 3] += c03;
               dst[d1Base + o] += c10; dst[d1Base + o + 1] += c11; dst[d1Base + o + 2] += c12; dst[d1Base + o + 3] += c13;
               dst[d2Base + o] += c20; dst[d2Base + o + 1] += c21; dst[d2Base + o + 2] += c22; dst[d2Base + o + 3] += c23;
               dst[d3Base + o] += c30; dst[d3Base + o + 1] += c31; dst[d3Base + o + 2] += c32; dst[d3Base + o + 3] += c33;
            }
            else if(mode == 1)
            {
               dst[d0Base + o] = gelu(c00); dst[d0Base + o + 1] = gelu(c01); dst[d0Base + o + 2] = gelu(c02); dst[d0Base + o + 3] = gelu(c03);
               dst[d1Base + o] = gelu(c10); dst[d1Base + o + 1] = gelu(c11); dst[d1Base + o + 2] = gelu(c12); dst[d1Base + o + 3] = gelu(c13);
               dst[d2Base + o] = gelu(c20); dst[d2Base + o + 1] = gelu(c21); dst[d2Base + o + 2] = gelu(c22); dst[d2Base + o + 3] = gelu(c23);
               dst[d3Base + o] = gelu(c30); dst[d3Base + o + 1] = gelu(c31); dst[d3Base + o + 2] = gelu(c32); dst[d3Base + o + 3] = gelu(c33);
            }
            else
            {
               dst[d0Base + o] = c00; dst[d0Base + o + 1] = c01; dst[d0Base + o + 2] = c02; dst[d0Base + o + 3] = c03;
               dst[d1Base + o] = c10; dst[d1Base + o + 1] = c11; dst[d1Base + o + 2] = c12; dst[d1Base + o + 3] = c13;
               dst[d2Base + o] = c20; dst[d2Base + o + 1] = c21; dst[d2Base + o + 2] = c22; dst[d2Base + o + 3] = c23;
               dst[d3Base + o] = c30; dst[d3Base + o + 1] = c31; dst[d3Base + o + 2] = c32; dst[d3Base + o + 3] = c33;
            }
            o += 4;
            rowBase += stride4;
         }
         while(o < outDim)
         {
            b0 = w[bOff + o];
            c00 = b0; c10 = b0; c20 = b0; c30 = b0;
            s0 = s0Base; s1 = s1Base; s2 = s2Base; s3 = s3Base;
            w0 = rowBase;
            k = 0;
            while(k < inDim)
            {
               b0 = w[w0];
               c00 += s[s0] * b0; c10 += s[s1] * b0; c20 += s[s2] * b0; c30 += s[s3] * b0;
               k++; s0++; s1++; s2++; s3++; w0++;
            }
            if(mode == 2)
            {
               dst[d0Base + o] += c00; dst[d1Base + o] += c10; dst[d2Base + o] += c20; dst[d3Base + o] += c30;
            }
            else if(mode == 1)
            {
               dst[d0Base + o] = gelu(c00); dst[d1Base + o] = gelu(c10); dst[d2Base + o] = gelu(c20); dst[d3Base + o] = gelu(c30);
            }
            else
            {
               dst[d0Base + o] = c00; dst[d1Base + o] = c10; dst[d2Base + o] = c20; dst[d3Base + o] = c30;
            }
            o++;
            rowBase += inDim;
         }
      }

      public static function evaluate(
         observation:Object,
         legalActions:Array,
         data:Object,
         weights:Vector.<Number>,
         temperature:Number = 0.0,
         actionUniforms:Array = null,
         diffConfig:Object = null
      ) : Object
      {
         var job:Object = beginEval(observation,legalActions,data,weights,temperature,actionUniforms,diffConfig);
         while(!stepEval(job,1000000)) {}
         return job.result;
      }

      public static function beginEval(
         observation:Object,
         legalActions:Array,
         data:Object,
         weights:Vector.<Number>,
         temperature:Number = 0.0,
         actionUniforms:Array = null,
         diffConfig:Object = null
      ) : Object
      {
         var vocab:Object = buildVocab(data.CARD_IDS as Array);
         var off:Object = data.OFFSETS;
         var D:int = int(data.D_MODEL);
         var H:int = int(data.N_HEADS);
         var Dh:int = int(D / H);
         var nLayers:int = int(data.N_LAYERS);
         var ffnDim:int = int(data.FFN_DIM);
         var useHistory:Boolean = Boolean(data.USE_HISTORY);
         var scale:Number = 1.0 / Math.sqrt(Number(Dh));

         var seat:int = int(observation.seat);
         var oppSeat:int = 1 - seat;
         var ownP:Object = observation.players[seat];
         var oppP:Object = observation.players[oppSeat];
         if(ownP.seat != seat)
         {
            ownP = observation.players[0].seat == seat ? observation.players[0] : observation.players[1];
            oppP = observation.players[0].seat == oppSeat ? observation.players[0] : observation.players[1];
         }

         // Build live card metadata table so rebalanced & custom modded cards use live stats!
         var liveDefs:Object = {};
         var i:int;
         var j:int;
         var r:int;
         var handList:Array = observation.hand as Array;
         if(handList != null)
         {
            for(i = 0; i < handList.length; i++) registerLiveCard(handList[i],vocab,data,liveDefs);
         }
         var weatherList:Array = observation.weather as Array;
         if(weatherList != null)
         {
            for(i = 0; i < weatherList.length; i++) registerLiveCard(weatherList[i],vocab,data,liveDefs);
         }
         if(ownP.leader != null) registerLiveCard(ownP.leader,vocab,data,liveDefs);
         if(oppP.leader != null) registerLiveCard(oppP.leader,vocab,data,liveDefs);
         var gList:Array = ownP.graveyard as Array;
         if(gList != null) for(i = 0; i < gList.length; i++) registerLiveCard(gList[i],vocab,data,liveDefs);
         gList = oppP.graveyard as Array;
         if(gList != null) for(i = 0; i < gList.length; i++) registerLiveCard(gList[i],vocab,data,liveDefs);
         for(r = 0; r < 3; r++)
         {
            var rnPre:String = String(ROWS[r]);
            if(ownP.modifiers != null && ownP.modifiers[rnPre] != null) registerLiveCard(ownP.modifiers[rnPre],vocab,data,liveDefs);
            if(oppP.modifiers != null && oppP.modifiers[rnPre] != null) registerLiveCard(oppP.modifiers[rnPre],vocab,data,liveDefs);
            var rcPre:Array = ownP.rows[rnPre].cards as Array;
            if(rcPre != null) for(i = 0; i < rcPre.length; i++) registerLiveCard(rcPre[i],vocab,data,liveDefs);
            rcPre = oppP.rows[rnPre].cards as Array;
            if(rcPre != null) for(i = 0; i < rcPre.length; i++) registerLiveCard(rcPre[i],vocab,data,liveDefs);
         }

         // Weather & horn flags
         var wFlags:Array = [false,false,false];
         if(weatherList != null)
         {
            for(i = 0; i < weatherList.length; i++)
            {
               var wDef:Object = resolveCardDef(int(weatherList[i].template_id),vocab,data,liveDefs);
               if(wDef != null)
               {
                  var weffs:Array = wDef.effects as Array;
                  if(hasEffect(weffs,23)) wFlags[0] = true;
                  if(hasEffect(weffs,24)) wFlags[1] = true;
                  if(hasEffect(weffs,25)) wFlags[2] = true;
               }
            }
         }

         var ownHorns:Array = [false,false,false];
         var oppHorns:Array = [false,false,false];
         var ownModH:Array = [false,false,false];
         var oppModH:Array = [false,false,false];
         var ownRowsTids:Array = [[],[],[]];
         var oppRowsTids:Array = [[],[],[]];
         var ownRowScores:Array = [0,0,0];
         var oppRowScores:Array = [0,0,0];
         var instMap:Object = {};
         var ownBoardLiveScore:Object = {};

         // Index hand & leader instances
         if(handList != null)
         {
            for(i = 0; i < handList.length; i++)
            {
               if(handList[i].instance_id != null) instMap[String(handList[i].instance_id)] = int(handList[i].template_id);
            }
         }
         if(ownP.leader != null && ownP.leader.instance_id != null) instMap[String(ownP.leader.instance_id)] = int(ownP.leader.template_id);
         if(oppP.leader != null && oppP.leader.instance_id != null) instMap[String(oppP.leader.instance_id)] = int(oppP.leader.template_id);

         var ownMaxNH:int = 0;
         var oppMaxNH:int = 0;
         for(r = 0; r < 3; r++)
         {
            var rName:String = String(ROWS[r]);
            var modC:Object = ownP.modifiers != null ? ownP.modifiers[rName] : null;
            if(modC != null)
            {
               var mDef:Object = resolveCardDef(int(modC.template_id),vocab,data,liveDefs);
               if(mDef != null && hasHornDef(mDef.effects as Array))
               {
                  ownModH[r] = true;
                  ownHorns[r] = true;
               }
            }
            modC = oppP.modifiers != null ? oppP.modifiers[rName] : null;
            if(modC != null)
            {
               mDef = resolveCardDef(int(modC.template_id),vocab,data,liveDefs);
               if(mDef != null && hasHornDef(mDef.effects as Array))
               {
                  oppModH[r] = true;
                  oppHorns[r] = true;
               }
            }

            var rCards:Array = ownP.rows[rName].cards as Array;
            for(i = 0; i < rCards.length; i++)
            {
               var cObj:Object = rCards[i];
               var ctid:int = int(cObj.template_id);
               var cDefR:Object = resolveCardDef(ctid,vocab,data,liveDefs);
               var csc:int = cObj.score != null ? int(cObj.score) : int(cObj.power);
               (ownRowsTids[r] as Array).push(ctid);
               ownRowScores[r] = int(ownRowScores[r]) + csc;
               if(cObj.instance_id != null)
               {
                  instMap[String(cObj.instance_id)] = ctid;
                  ownBoardLiveScore[String(cObj.instance_id)] = csc;
               }
               if(cDefR != null)
               {
                  var ceffs:Array = cDefR.effects as Array;
                  var ctypes:int = int(cDefR.types);
                  if(hasEffect(ceffs,27) || (r == 0 && hasEffect(ceffs,18)) || (r == 1 && hasEffect(ceffs,19)) || (r == 2 && hasEffect(ceffs,20)))
                     ownHorns[r] = true;
                  if((ctypes & 8) != 0 && (ctypes & 128) == 0 && csc > ownMaxNH) ownMaxNH = csc;
               }
            }

            rCards = oppP.rows[rName].cards as Array;
            for(i = 0; i < rCards.length; i++)
            {
               cObj = rCards[i];
               ctid = int(cObj.template_id);
               cDefR = resolveCardDef(ctid,vocab,data,liveDefs);
               csc = cObj.score != null ? int(cObj.score) : int(cObj.power);
               (oppRowsTids[r] as Array).push(ctid);
               oppRowScores[r] = int(oppRowScores[r]) + csc;
               if(cObj.instance_id != null) instMap[String(cObj.instance_id)] = ctid;
               if(cDefR != null)
               {
                  ceffs = cDefR.effects as Array;
                  ctypes = int(cDefR.types);
                  if(hasEffect(ceffs,27) || (r == 0 && hasEffect(ceffs,18)) || (r == 1 && hasEffect(ceffs,19)) || (r == 2 && hasEffect(ceffs,20)))
                     oppHorns[r] = true;
                  if((ctypes & 8) != 0 && (ctypes & 128) == 0 && csc > oppMaxNH) oppMaxNH = csc;
               }
            }
         }
         // Also index graveyards for medic/choice targets
         gList = ownP.graveyard as Array;
         if(gList != null) for(i = 0; i < gList.length; i++) if(gList[i].instance_id != null) instMap[String(gList[i].instance_id)] = int(gList[i].template_id);
         gList = oppP.graveyard as Array;
         if(gList != null) for(i = 0; i < gList.length; i++) if(gList[i].instance_id != null) instMap[String(gList[i].instance_id)] = int(gList[i].template_id);

         var globalMaxNH:int = ownMaxNH > oppMaxNH ? ownMaxNH : oppMaxNH;
         var ownAtMax:int = 0;
         var oppAtMax:int = 0;
         if(globalMaxNH > 0)
         {
            for(r = 0; r < 3; r++)
            {
               rName = String(ROWS[r]);
               rCards = ownP.rows[rName].cards as Array;
               for(i = 0; i < rCards.length; i++)
               {
                  cDefR = resolveCardDef(int(rCards[i].template_id),vocab,data,liveDefs);
                  csc = rCards[i].score != null ? int(rCards[i].score) : int(rCards[i].power);
                  if(cDefR != null && (int(cDefR.types) & 8) != 0 && (int(cDefR.types) & 128) == 0 && csc == globalMaxNH) ownAtMax++;
               }
               rCards = oppP.rows[rName].cards as Array;
               for(i = 0; i < rCards.length; i++)
               {
                  cDefR = resolveCardDef(int(rCards[i].template_id),vocab,data,liveDefs);
                  csc = rCards[i].score != null ? int(rCards[i].score) : int(rCards[i].power);
                  if(cDefR != null && (int(cDefR.types) & 8) != 0 && (int(cDefR.types) & 128) == 0 && csc == globalMaxNH) oppAtMax++;
               }
            }
         }

         // === ENCODE ENTITIES ===
         var entIds:Vector.<int> = new Vector.<int>(MAX_ENTITIES,true);
         var entZones:Vector.<int> = new Vector.<int>(MAX_ENTITIES,true);
         var entFeats:Vector.<Number> = new Vector.<Number>(MAX_ENTITIES * ENTITY_FEAT_DIM,true);
         var entCount:int = 0;

         var pushEnt:Function = function(tid:int, zone:int, liveSc:Number, copyCnt:Number, scT:Boolean, wth:Boolean, hrn:Boolean) : void
         {
            if(entCount >= MAX_BOARD_ENTITIES) return;
            var dObj:Object = resolveCardDef(tid,vocab,data,liveDefs);
            if(dObj == null) return;
            entIds[entCount] = int(dObj.vid);
            entZones[entCount] = zone;
            fillCardFeats(entFeats,entCount * ENTITY_FEAT_DIM,int(dObj.power),int(dObj.types),dObj.effects as Array,liveSc,copyCnt,scT,wth,hrn);
            entCount++;
         };

         // 1. Own hand
         if(handList != null)
         {
            for(i = 0; i < handList.length; i++)
            {
               ctid = int(handList[i].template_id);
               cDefR = resolveCardDef(ctid,vocab,data,liveDefs);
               if(cDefR != null) pushEnt(ctid,ZONE_OWN_HAND,Number(cDefR.power),1.0,false,false,false);
            }
         }
         // 2. Own board rows
         var ownRowZones:Array = [ZONE_OWN_MELEE,ZONE_OWN_RANGED,ZONE_OWN_SIEGE];
         for(r = 0; r < 3; r++)
         {
            rCards = ownP.rows[ROWS[r]].cards as Array;
            for(i = 0; i < rCards.length; i++)
            {
               ctid = int(rCards[i].template_id);
               cDefR = resolveCardDef(ctid,vocab,data,liveDefs);
               csc = rCards[i].score != null ? int(rCards[i].score) : int(rCards[i].power);
               if(cDefR != null)
               {
                  var isH:Boolean = (int(cDefR.types) & 128) != 0;
                  pushEnt(ctid,int(ownRowZones[r]),Number(csc),1.0,globalMaxNH > 0 && !isH && csc == globalMaxNH,Boolean(wFlags[r]),Boolean(ownHorns[r]));
               }
            }
         }
         // 3. Opp board rows
         var oppRowZones:Array = [ZONE_OPP_MELEE,ZONE_OPP_RANGED,ZONE_OPP_SIEGE];
         for(r = 0; r < 3; r++)
         {
            rCards = oppP.rows[ROWS[r]].cards as Array;
            for(i = 0; i < rCards.length; i++)
            {
               ctid = int(rCards[i].template_id);
               cDefR = resolveCardDef(ctid,vocab,data,liveDefs);
               csc = rCards[i].score != null ? int(rCards[i].score) : int(rCards[i].power);
               if(cDefR != null)
               {
                  isH = (int(cDefR.types) & 128) != 0;
                  pushEnt(ctid,int(oppRowZones[r]),Number(csc),1.0,globalMaxNH > 0 && !isH && csc == globalMaxNH,Boolean(wFlags[r]),Boolean(oppHorns[r]));
               }
            }
         }
         // 4. Leaders, Weather, Modifiers
         if(ownP.leader != null) pushEnt(int(ownP.leader.template_id),ZONE_OWN_LEADER,ownP.leader_used ? 0.0 : 1.0,1.0,false,false,false);
         if(oppP.leader != null) pushEnt(int(oppP.leader.template_id),ZONE_OPP_LEADER,oppP.leader_used ? 0.0 : 1.0,1.0,false,false,false);
         if(weatherList != null)
         {
            for(i = 0; i < weatherList.length; i++) pushEnt(int(weatherList[i].template_id),ZONE_WEATHER,0.0,1.0,false,true,false);
         }
         var ownModZones:Array = [ZONE_OWN_MOD_MELEE,ZONE_OWN_MOD_RANGED,ZONE_OWN_MOD_SIEGE];
         var oppModZones:Array = [ZONE_OPP_MOD_MELEE,ZONE_OPP_MOD_RANGED,ZONE_OPP_MOD_SIEGE];
         for(r = 0; r < 3; r++)
         {
            if(ownP.modifiers != null && ownP.modifiers[ROWS[r]] != null)
               pushEnt(int(ownP.modifiers[ROWS[r]].template_id),int(ownModZones[r]),0.0,1.0,false,false,true);
            if(oppP.modifiers != null && oppP.modifiers[ROWS[r]] != null)
               pushEnt(int(oppP.modifiers[ROWS[r]].template_id),int(oppModZones[r]),0.0,1.0,false,false,true);
         }
         // 5. Known opponent hand (strictly public/decoyed/revealed cards only)
         var oppKnownMap:Object = {};
         var oppKnownArr:Array = observation.opp_known_hand as Array;
         if(oppKnownArr != null)
         {
            for(i = 0; i < oppKnownArr.length; i++)
            {
               var ktid:String = String(oppKnownArr[i]);
               oppKnownMap[ktid] = oppKnownMap.hasOwnProperty(ktid) ? int(oppKnownMap[ktid]) + 1 : 1;
            }
            var sortedK:Array = sortNumericKeys(oppKnownMap);
            for(i = 0; i < sortedK.length; i++)
            {
               ctid = int(sortedK[i]);
               cDefR = resolveCardDef(ctid,vocab,data,liveDefs);
               if(cDefR != null) pushEnt(ctid,ZONE_OPP_KNOWN_HAND,Number(cDefR.power),Number(oppKnownMap[String(ctid)]),false,false,false);
            }
         }
         // 6. Own & opp graveyards (sorted by template_id)
         var ownGMap:Object = {};
         gList = ownP.graveyard as Array;
         if(gList != null)
         {
            for(i = 0; i < gList.length; i++)
            {
               ktid = String(gList[i].template_id);
               ownGMap[ktid] = ownGMap.hasOwnProperty(ktid) ? int(ownGMap[ktid]) + 1 : 1;
            }
            sortedK = sortNumericKeys(ownGMap);
            for(i = 0; i < sortedK.length; i++)
            {
               ctid = int(sortedK[i]);
               cDefR = resolveCardDef(ctid,vocab,data,liveDefs);
               if(cDefR != null) pushEnt(ctid,ZONE_OWN_GRAVE,Number(cDefR.power),Number(ownGMap[String(ctid)]),false,false,false);
            }
         }
         var oppGMap:Object = {};
         gList = oppP.graveyard as Array;
         if(gList != null)
         {
            for(i = 0; i < gList.length; i++)
            {
               ktid = String(gList[i].template_id);
               oppGMap[ktid] = oppGMap.hasOwnProperty(ktid) ? int(oppGMap[ktid]) + 1 : 1;
            }
            sortedK = sortNumericKeys(oppGMap);
            for(i = 0; i < sortedK.length; i++)
            {
               ctid = int(sortedK[i]);
               cDefR = resolveCardDef(ctid,vocab,data,liveDefs);
               if(cDefR != null) pushEnt(ctid,ZONE_OPP_GRAVE,Number(cDefR.power),Number(oppGMap[String(ctid)]),false,false,false);
            }
         }
         // 7. Own remaining deck multiset (order erased!)
         var ownDeckMap:Object = {};
         var ownDeckArr:Array = observation.own_rem_deck as Array;
         if(ownDeckArr != null)
         {
            for(i = 0; i < ownDeckArr.length; i++)
            {
               ktid = String(ownDeckArr[i]);
               ownDeckMap[ktid] = ownDeckMap.hasOwnProperty(ktid) ? int(ownDeckMap[ktid]) + 1 : 1;
            }
            sortedK = sortNumericKeys(ownDeckMap);
            for(i = 0; i < sortedK.length; i++)
            {
               ctid = int(sortedK[i]);
               cDefR = resolveCardDef(ctid,vocab,data,liveDefs);
               if(cDefR != null) pushEnt(ctid,ZONE_OWN_REM_DECK,Number(cDefR.power),Number(ownDeckMap[String(ctid)]),false,false,false);
            }
         }
         // 8. Public Turn History (last 28 events)
         var histArr:Array = useHistory ? (observation.public_history as Array) : null;
         if(histArr != null && histArr.length > 0)
         {
            var hStart:int = histArr.length > MAX_HIST_ENTITIES ? histArr.length - MAX_HIST_ENTITIES : 0;
            var hN:int = histArr.length - hStart;
            for(var hi:int = 0; hi < hN; hi++)
            {
               if(entCount >= MAX_ENTITIES) break;
               var ev:Object = histArr[hStart + hi];
               var evKind:int = int(ev.kind);
               var isRE:Boolean = evKind == 5;
               var evSeat:int = int(ev.seat);
               var hZone:int = (evKind == 1 || evKind == 3) ? (evSeat == seat ? ZONE_HIST_OWN_PLAY : ZONE_HIST_OPP_PLAY) : ZONE_HIST_EVENT;
               var evTid:int = int(ev.template_id);
               var evDef:Object = evTid != 0 ? resolveCardDef(evTid,vocab,data,liveDefs) : null;
               var evVid:int = evDef != null ? int(evDef.vid) : 0;
               entIds[entCount] = evVid;
               entZones[entCount] = hZone;
               var hb:int = entCount * ENTITY_FEAT_DIM;
               var recency:Number = hN <= 1 ? 1.0 : Number(hi) / Number(hN - 1);
               var sOwnH:Number;
               var sOppH:Number;
               var hOwnH:Number;
               var hOppH:Number;
               var aSign:Number;
               if(isRE)
               {
                  var s0:Number = Number(ev.score_actor);
                  var s1:Number = Number(ev.score_opp);
                  var hh0:Number = Number(ev.hand_actor);
                  var hh1:Number = Number(ev.hand_opp);
                  aSign = evSeat == seat ? 1.0 : (evSeat == oppSeat ? -1.0 : 0.0);
                  if(seat == 0) { sOwnH = s0; sOppH = s1; hOwnH = hh0; hOppH = hh1; }
                  else { sOwnH = s1; sOppH = s0; hOwnH = hh1; hOppH = hh0; }
               }
               else
               {
                  if(evSeat == seat)
                  {
                     sOwnH = Number(ev.score_actor); sOppH = Number(ev.score_opp);
                     hOwnH = Number(ev.hand_actor); hOppH = Number(ev.hand_opp);
                     aSign = 1.0;
                  }
                  else
                  {
                     sOwnH = Number(ev.score_opp); sOppH = Number(ev.score_actor);
                     hOwnH = Number(ev.hand_opp); hOppH = Number(ev.hand_actor);
                     aSign = -1.0;
                  }
               }
               entFeats[hb + 0] = evDef != null ? Number(evDef.power) / 15.0 : 0.0;
               entFeats[hb + 1] = recency;
               entFeats[hb + 2] = Number(ev.round_index) / 2.0;
               entFeats[hb + 3] = aSign;
               if(evKind >= 1 && evKind <= 5) entFeats[hb + 3 + evKind] = 1.0;
               entFeats[hb + 9] = clamp(sOwnH / 100.0,-2.0,2.0);
               entFeats[hb + 10] = clamp(sOppH / 100.0,-2.0,2.0);
               entFeats[hb + 11] = clamp((sOwnH - sOppH) / 100.0,-2.0,2.0);
               entFeats[hb + 12] = hOwnH / 12.0;
               entFeats[hb + 13] = hOppH / 12.0;
               // RoundEnd always occurs after both players have passed (matches Rust engine.rs:2159)
               entFeats[hb + 14] = (isRE || Boolean(ev.opp_passed)) ? 1.0 : 0.0;
               entFeats[hb + 15] = Number(ev.row) / 3.0;
               if(evDef != null)
               {
                  var heffs:Array = evDef.effects as Array;
                  var htypes:int = int(evDef.types);
                  var hClear:Boolean = hasEffect(heffs,30);
                  entFeats[hb + 16] = (htypes & 128) != 0 ? 1.0 : 0.0;
                  entFeats[hb + 17] = (htypes & 256) != 0 ? 1.0 : 0.0;
                  entFeats[hb + 18] = hasEffect(heffs,33) ? 1.0 : 0.0;
                  entFeats[hb + 19] = (htypes == (32 | 512) && hasEffect(heffs,26)) ? 1.0 : 0.0;
                  entFeats[hb + 20] = isScorchDef(htypes,heffs) ? 1.0 : 0.0;
                  entFeats[hb + 21] = hasEffect(heffs,31) ? 1.0 : 0.0;
                  entFeats[hb + 22] = ((htypes & 16) != 0 && !hClear) ? 1.0 : 0.0;
                  entFeats[hb + 23] = hClear ? 1.0 : 0.0;
               }
               entCount++;
            }
         }
         if(entCount == 0) entCount = 1;

         // === ENCODE GLOBAL FEATURES (64) ===
         var gFeats:Vector.<Number> = new Vector.<Number>(GLOBAL_FEAT_DIM,true);
         var ownScore:Number = Number(observation.scores[seat]);
         var oppScore:Number = Number(observation.scores[oppSeat]);
         var ownLives:int = int(observation.lives[seat]);
         var oppLives:int = int(observation.lives[oppSeat]);
         var ownPassed:Boolean = Boolean(ownP.passed);
         var oppPassed:Boolean = Boolean(oppP.passed);
         var roundIdx:int = int(observation.round) - 1;
         if(observation.round_index != null) roundIdx = int(observation.round_index);
         if(roundIdx < 0) roundIdx = 0;
         if(roundIdx > 2) roundIdx = 2;
         var roundsPlayed:int = observation.rounds_played != null ? int(observation.rounds_played) : (observation.round_results is Array ? observation.round_results.length : 0);

         gFeats[roundIdx] = 1.0;
         gFeats[3] = Number(roundsPlayed) / 3.0;
         gFeats[4] = int(observation.initiative) == seat ? 1.0 : 0.0;
         gFeats[5] = Number(ownLives) / 2.0;
         gFeats[6] = Number(oppLives) / 2.0;
         gFeats[7] = ownLives <= 1 ? 1.0 : 0.0;
         gFeats[8] = oppLives <= 1 ? 1.0 : 0.0;
         gFeats[9] = clamp(ownScore / 100.0,-2.0,2.0);
         gFeats[10] = clamp(oppScore / 100.0,-2.0,2.0);
         gFeats[11] = clamp((ownScore - oppScore) / 100.0,-2.0,2.0);
         gFeats[12] = ownScore > oppScore ? 1.0 : (ownScore < oppScore ? -1.0 : 0.0);
         for(r = 0; r < 3; r++)
         {
            gFeats[13 + r] = clamp(Number(ownRowScores[r]) / 50.0,0.0,3.0);
            gFeats[16 + r] = clamp(Number(oppRowScores[r]) / 50.0,0.0,3.0);
            gFeats[19 + r] = wFlags[r] ? 1.0 : 0.0;
            gFeats[22 + r] = ownHorns[r] ? 1.0 : 0.0;
            gFeats[25 + r] = oppHorns[r] ? 1.0 : 0.0;
         }
         var ownH:Number = Number(ownP.hand_count);
         var oppH:Number = Number(oppP.hand_count);
         gFeats[28] = ownH / 12.0;
         gFeats[29] = oppH / 12.0;
         gFeats[30] = clamp((ownH - oppH) / 10.0,-1.5,1.5);
         gFeats[31] = Number(ownP.deck_count) / 30.0;
         gFeats[32] = Number(oppP.deck_count) / 30.0;
         gFeats[33] = ownPassed ? 1.0 : 0.0;
         gFeats[34] = oppPassed ? 1.0 : 0.0;
         gFeats[35] = (ownP.leader != null && !ownP.leader_used) ? 1.0 : 0.0;
         gFeats[36] = (oppP.leader != null && !oppP.leader_used) ? 1.0 : 0.0;
         var ownFac:int = int(ownP.faction);
         var oppFac:int = int(oppP.faction);
         if(ownFac >= 0 && ownFac < 6) gFeats[37 + ownFac] = 1.0;
         if(oppFac >= 0 && oppFac < 6) gFeats[43 + oppFac] = 1.0;
         gFeats[49 + pendingIndex(observation.pending_choice)] = 1.0;
         gFeats[57] = Number(globalMaxNH) / 20.0;
         gFeats[58] = Number(ownMaxNH) / 20.0;
         gFeats[59] = Number(oppMaxNH) / 20.0;
         gFeats[60] = Number(ownAtMax) / 4.0;
         gFeats[61] = Number(oppAtMax) / 4.0;
         gFeats[62] = Number(ownP.graveyard != null ? ownP.graveyard.length : 0) / 20.0;
         gFeats[63] = Number(oppP.graveyard != null ? oppP.graveyard.length : 0) / 20.0;

         // === FORWARD PASS: EMBEDDING + TRANSFORMER TRUNK ===
         var S:int = 1 + entCount;
         var tokens:Vector.<Number> = new Vector.<Number>(S * D,true);
         var tmpD:Vector.<Number> = new Vector.<Number>(D,true);
         var tmpD2:Vector.<Number> = new Vector.<Number>(D,true);
         var isHistTok:Vector.<Boolean> = new Vector.<Boolean>(S,true);

         // Global token [0]
         linearVec(gFeats,0,tmpD,0,weights,int(off.global_proj_0_w),int(off.global_proj_0_b),GLOBAL_FEAT_DIM,D,true);
         linearVec(tmpD,0,tokens,0,weights,int(off.global_proj_2_w),int(off.global_proj_2_b),D,D,false);

         // Entity tokens [1..S-1]
         var cardEmbOff:int = int(off.card_emb);
         var zoneEmbOff:int = int(off.zone_emb);
         var efW:int = int(off.entity_feat_proj_w);
         var efB:int = int(off.entity_feat_proj_b);
         for(var ei:int = 0; ei < entCount; ei++)
         {
            var tOff:int = (1 + ei) * D;
            var vidE:int = entIds[ei];
            var zE:int = entZones[ei];
            isHistTok[1 + ei] = zE >= 21;
            linearVec(entFeats,ei * ENTITY_FEAT_DIM,tokens,tOff,weights,efW,efB,ENTITY_FEAT_DIM,D,false);
            var cEmbRow:int = cardEmbOff + vidE * D;
            var zEmbRow:int = zoneEmbOff + zE * D;
            for(j = 0; j < D; j++)
            {
               tokens[tOff + j] += weights[cEmbRow + j] + weights[zEmbRow + j];
            }
         }

         // Calibrated difficulty options (100% backward compatible with plain temperature)
         var maxLogitDrop:Number = (diffConfig != null && diffConfig.max_logit_drop != null) ? Number(diffConfig.max_logit_drop) : 0.0;
         var blunderGuard:Boolean = (diffConfig != null && diffConfig.blunder_guard === true);
         var passBias:Number = (diffConfig != null && diffConfig.pass_bias != null) ? Number(diffConfig.pass_bias) : 0.0;

         var lDis:Boolean = leadersDisabled(ownP,oppP,vocab,data,liveDefs);
         var actN:int = legalActions.length < MAX_ACTIONS ? legalActions.length : MAX_ACTIONS;
         return {
            done:false,
            result:null,
            stage:0,
            li:0,
            si:0,
            h:0,
            ai:0,
            observation:observation,
            legalActions:legalActions,
            data:data,
            weights:weights,
            temperature:temperature,
            actionUniforms:actionUniforms,
            maxLogitDrop:maxLogitDrop,
            blunderGuard:blunderGuard,
            passBias:passBias,
            vocab:vocab,
            liveDefs:liveDefs,
            off:off,
            D:D,
            H:H,
            Dh:Dh,
            nLayers:nLayers,
            ffnDim:ffnDim,
            scale:scale,
            S:S,
            A:actN,
            hbOff:useHistory && off.hasOwnProperty("history_attn_bias") ? int(off.history_attn_bias) : -1,
            tokens:tokens,
            isHistTok:isHistTok,
            tmpD:tmpD,
            tmpD2:tmpD2,
            normBuf:new Vector.<Number>(S * D,true),
            qkvBuf:new Vector.<Number>(S * 3 * D,true),
            attnOut:new Vector.<Number>(S * D,true),
            attnScores:new Vector.<Number>(S,true),
            ffnBuf:new Vector.<Number>(4 * ffnDim,true),
            kvNorm:new Vector.<Number>(4 * D,true),
            kvBuf:new Vector.<Number>(S * 2 * D,true),
            actInVec:new Vector.<Number>(200,true),
            cardProjCache:{},
            actTok:new Vector.<Number>(D,true),
            qVec:new Vector.<Number>(D,true),
            xOut:new Vector.<Number>(D,true),
            polCat:new Vector.<Number>(2 * D,true),
            polNorm:new Vector.<Number>(2 * D,true),
            polOut1:new Vector.<Number>(1,true),
            logits:[],
            blunderFlags:new Vector.<Boolean>(actN,true),
            hasPositivePlay:false,
            winProb:0.5,
            pL:0.0,
            pD:0.0,
            pW:0.0,
            instMap:instMap,
            ownBoardLiveScore:ownBoardLiveScore,
            ownRowsTids:ownRowsTids,
            oppRowsTids:oppRowsTids,
            wFlags:wFlags,
            ownModH:ownModH,
            oppModH:oppModH,
            ownHalfW:halfWeatherEnabled(ownP,lDis,vocab,data,liveDefs),
            oppHalfW:halfWeatherEnabled(oppP,lDis,vocab,data,liveDefs),
            dblSpy:doubleSpyEnabled(ownP,oppP,lDis,vocab,data,liveDefs),
            beforeOwn:int(ownRowScores[0]) + int(ownRowScores[1]) + int(ownRowScores[2]),
            beforeOpp:int(oppRowScores[0]) + int(oppRowScores[1]) + int(oppRowScores[2]),
            ownScore:ownScore,
            oppScore:oppScore,
            ownLives:ownLives,
            oppLives:oppLives,
            oppPassed:oppPassed,
            pendingNull:observation.pending_choice == null,
            ownWinsTie:ownFac == 2 && oppFac != 2,
            oppWinsTie:oppFac == 2 && ownFac != 2,
            ownDeckMap:ownDeckMap,
            handList:handList
         };
      }

      public static function stepEval(job:Object, budgetMs:int = 10) : Boolean
      {
         if(job == null || job.done) return true;
         var timed:Boolean = budgetMs > 0 && budgetMs < 100000;
         var startMs:int = timed ? getTimer() : 0;
         var data:Object = job.data;
         var weights:Vector.<Number> = job.weights as Vector.<Number>;
         var off:Object = job.off;
         var vocab:Object = job.vocab;
         var liveDefs:Object = job.liveDefs;
         var D:int = int(job.D);
         var H:int = int(job.H);
         var Dh:int = int(job.Dh);
         var dhEnd8:int = Dh & ~7;
         var nLayers:int = int(job.nLayers);
         var ffnDim:int = int(job.ffnDim);
         var scale:Number = Number(job.scale);
         var S:int = int(job.S);
         var A:int = int(job.A);
         var hbOff:int = int(job.hbOff);
         var tokens:Vector.<Number> = job.tokens as Vector.<Number>;
         var isHistTok:Vector.<Boolean> = job.isHistTok as Vector.<Boolean>;
         var tmpD:Vector.<Number> = job.tmpD as Vector.<Number>;
         var tmpD2:Vector.<Number> = job.tmpD2 as Vector.<Number>;
         var normBuf:Vector.<Number> = job.normBuf as Vector.<Number>;
         var qkvBuf:Vector.<Number> = job.qkvBuf as Vector.<Number>;
         var attnOut:Vector.<Number> = job.attnOut as Vector.<Number>;
         var attnScores:Vector.<Number> = job.attnScores as Vector.<Number>;
         var ffnBuf:Vector.<Number> = job.ffnBuf as Vector.<Number>;
         var kvNorm:Vector.<Number> = job.kvNorm as Vector.<Number>;
         var kvBuf:Vector.<Number> = job.kvBuf as Vector.<Number>;
         var stride3D:int = 3 * D;
         var stride2D:int = 2 * D;
         var j:int;
         var d:int;
         var sj:int;

         while(!job.done)
         {
            var stage:int = int(job.stage);
            if(stage == 0)
            {
               // Layer norm1 + QKV projection (4-token register-tiled GEMM)
               var pfx:String = "b" + String(job.li) + "_";
               var n1W:int = int(off[pfx + "norm1_w"]);
               var n1B:int = int(off[pfx + "norm1_b"]);
               var qkvW:int = int(off[pfx + "qkv_w"]);
               var qkvB:int = int(off[pfx + "qkv_b"]);
               while(int(job.si) < S)
               {
                  var si:int = int(job.si);
                  if(si + 4 <= S)
                  {
                     layerNormVec(tokens,si * D,normBuf,si * D,weights,n1W,n1B,D);
                     layerNormVec(tokens,(si + 1) * D,normBuf,(si + 1) * D,weights,n1W,n1B,D);
                     layerNormVec(tokens,(si + 2) * D,normBuf,(si + 2) * D,weights,n1W,n1B,D);
                     layerNormVec(tokens,(si + 3) * D,normBuf,(si + 3) * D,weights,n1W,n1B,D);
                     linearMat4(normBuf,si * D,D,qkvBuf,si * stride3D,stride3D,weights,qkvW,qkvB,D,stride3D,0);
                     job.si = si + 4;
                  }
                  else
                  {
                     layerNormVec(tokens,si * D,normBuf,si * D,weights,n1W,n1B,D);
                     linearVec(normBuf,si * D,qkvBuf,si * stride3D,weights,qkvW,qkvB,D,stride3D,false);
                     job.si = si + 1;
                  }
                  if(timed && (getTimer() - startMs) >= budgetMs) return false;
               }
               job.stage = 1;
               job.h = 0;
               job.si = 0;
            }
            else if(stage == 1)
            {
               // Multi-head self-attention (8x unrolled inner loops + sparse V-sum + hoisted strides)
               while(int(job.h) < H)
               {
                  var h:int = int(job.h);
                  var hOff:int = h * Dh;
                  var hBias:Number = hbOff >= 0 ? weights[hbOff + h] : 0.0;
                  var useHBias:Boolean = hbOff >= 0 && hBias != 0.0;
                  var kStartOff:int = D + hOff;
                  var vStartOff:int = stride2D + hOff;
                  while(int(job.si) < S)
                  {
                     si = int(job.si);
                     var qBase:int = si * stride3D + hOff;
                     var maxSc:Number = -1e30;
                     var kBase:int = kStartOff;
                     for(sj = 0; sj < S; sj++)
                     {
                        var dot:Number = 0.0;
                        d = 0;
                        while(d < dhEnd8)
                        {
                           dot += qkvBuf[qBase + d] * qkvBuf[kBase + d]
                                + qkvBuf[qBase + d + 1] * qkvBuf[kBase + d + 1]
                                + qkvBuf[qBase + d + 2] * qkvBuf[kBase + d + 2]
                                + qkvBuf[qBase + d + 3] * qkvBuf[kBase + d + 3]
                                + qkvBuf[qBase + d + 4] * qkvBuf[kBase + d + 4]
                                + qkvBuf[qBase + d + 5] * qkvBuf[kBase + d + 5]
                                + qkvBuf[qBase + d + 6] * qkvBuf[kBase + d + 6]
                                + qkvBuf[qBase + d + 7] * qkvBuf[kBase + d + 7];
                           d += 8;
                        }
                        while(d < Dh)
                        {
                           dot += qkvBuf[qBase + d] * qkvBuf[kBase + d];
                           d++;
                        }
                        var sc:Number = dot * scale + (useHBias && isHistTok[sj] ? hBias : 0.0);
                        attnScores[sj] = sc;
                        if(sc > maxSc) maxSc = sc;
                        kBase += stride3D;
                     }
                     var expSum:Number = 0.0;
                     for(sj = 0; sj < S; sj++)
                     {
                        var diffSc:Number = attnScores[sj] - maxSc;
                        var eVal:Number = diffSc < -16.0 ? 0.0 : Math.exp(diffSc);
                        attnScores[sj] = eVal;
                        expSum += eVal;
                     }
                     var invExp:Number = 1.0 / expSum;
                     var outBase:int = si * D + hOff;
                     for(d = 0; d < Dh; d++) attnOut[outBase + d] = 0.0;
                     var vBase:int = vStartOff;
                     for(sj = 0; sj < S; sj++)
                     {
                        var prob:Number = attnScores[sj] * invExp;
                        if(prob > 1e-6)
                        {
                           d = 0;
                           while(d < dhEnd8)
                           {
                              attnOut[outBase + d] += prob * qkvBuf[vBase + d];
                              attnOut[outBase + d + 1] += prob * qkvBuf[vBase + d + 1];
                              attnOut[outBase + d + 2] += prob * qkvBuf[vBase + d + 2];
                              attnOut[outBase + d + 3] += prob * qkvBuf[vBase + d + 3];
                              attnOut[outBase + d + 4] += prob * qkvBuf[vBase + d + 4];
                              attnOut[outBase + d + 5] += prob * qkvBuf[vBase + d + 5];
                              attnOut[outBase + d + 6] += prob * qkvBuf[vBase + d + 6];
                              attnOut[outBase + d + 7] += prob * qkvBuf[vBase + d + 7];
                              d += 8;
                           }
                           while(d < Dh)
                           {
                              attnOut[outBase + d] += prob * qkvBuf[vBase + d];
                              d++;
                           }
                        }
                        vBase += stride3D;
                     }
                     job.si = si + 1;
                     if(timed && ((si & 3) == 3) && (getTimer() - startMs) >= budgetMs) return false;
                  }
                  job.h = h + 1;
                  job.si = 0;
                  if(timed && (getTimer() - startMs) >= budgetMs) return false;
               }
               job.stage = 2;
               job.si = 0;
            }
            else if(stage == 2)
            {
               // Output projection + Residual + Norm2 + FFN + Residual (4-token register-tiled GEMM)
               pfx = "b" + String(job.li) + "_";
               var prjW:int = int(off[pfx + "proj_w"]);
               var prjB:int = int(off[pfx + "proj_b"]);
               var n2W:int = int(off[pfx + "norm2_w"]);
               var n2B:int = int(off[pfx + "norm2_b"]);
               var f0W:int = int(off[pfx + "ffn0_w"]);
               var f0B:int = int(off[pfx + "ffn0_b"]);
               var f2W:int = int(off[pfx + "ffn2_w"]);
               var f2B:int = int(off[pfx + "ffn2_b"]);
               while(int(job.si) < S)
               {
                  si = int(job.si);
                  var tkBase:int = si * D;
                  if(si + 4 <= S)
                  {
                     linearMat4(attnOut,tkBase,D,tokens,tkBase,D,weights,prjW,prjB,D,D,2);
                     layerNormVec(tokens,tkBase,kvNorm,0,weights,n2W,n2B,D);
                     layerNormVec(tokens,tkBase + D,kvNorm,D,weights,n2W,n2B,D);
                     layerNormVec(tokens,tkBase + stride2D,kvNorm,stride2D,weights,n2W,n2B,D);
                     layerNormVec(tokens,tkBase + stride3D,kvNorm,stride3D,weights,n2W,n2B,D);
                     linearMat4(kvNorm,0,D,ffnBuf,0,ffnDim,weights,f0W,f0B,D,ffnDim,1);
                     linearMat4(ffnBuf,0,ffnDim,tokens,tkBase,D,weights,f2W,f2B,ffnDim,D,2);
                     job.si = si + 4;
                  }
                  else
                  {
                     linearVecAdd(attnOut,tkBase,tokens,tkBase,weights,prjW,prjB,D,D);
                     layerNormVec(tokens,tkBase,tmpD,0,weights,n2W,n2B,D);
                     linearVec(tmpD,0,ffnBuf,0,weights,f0W,f0B,D,ffnDim,true);
                     linearVecAdd(ffnBuf,0,tokens,tkBase,weights,f2W,f2B,ffnDim,D);
                     job.si = si + 1;
                  }
                  if(timed && (getTimer() - startMs) >= budgetMs) return false;
               }
               job.li = int(job.li) + 1;
               job.si = 0;
               job.stage = int(job.li) < nLayers ? 0 : 3;
            }
            else if(stage == 3)
            {
               // Final norm + ActionCrossAttention KV precompute (4-token tiled) + Fair value head
               var fnW:int = int(off.final_norm_w);
               var fnB:int = int(off.final_norm_b);
               var actNkvW:int = int(off.act_norm_kv_w);
               var actNkvB:int = int(off.act_norm_kv_b);
               var actKvW:int = int(off.act_kv_w);
               var actKvB:int = int(off.act_kv_b);
               while(int(job.si) < S)
               {
                  si = int(job.si);
                  if(si + 4 <= S)
                  {
                     layerNormVec(tokens,si * D,normBuf,si * D,weights,fnW,fnB,D);
                     layerNormVec(tokens,(si + 1) * D,normBuf,(si + 1) * D,weights,fnW,fnB,D);
                     layerNormVec(tokens,(si + 2) * D,normBuf,(si + 2) * D,weights,fnW,fnB,D);
                     layerNormVec(tokens,(si + 3) * D,normBuf,(si + 3) * D,weights,fnW,fnB,D);
                     layerNormVec(normBuf,si * D,kvNorm,0,weights,actNkvW,actNkvB,D);
                     layerNormVec(normBuf,(si + 1) * D,kvNorm,D,weights,actNkvW,actNkvB,D);
                     layerNormVec(normBuf,(si + 2) * D,kvNorm,stride2D,weights,actNkvW,actNkvB,D);
                     layerNormVec(normBuf,(si + 3) * D,kvNorm,stride3D,weights,actNkvW,actNkvB,D);
                     linearMat4(kvNorm,0,D,kvBuf,si * stride2D,stride2D,weights,actKvW,actKvB,D,stride2D,0);
                     job.si = si + 4;
                  }
                  else
                  {
                     layerNormVec(tokens,si * D,normBuf,si * D,weights,fnW,fnB,D);
                     layerNormVec(normBuf,si * D,kvNorm,0,weights,actNkvW,actNkvB,D);
                     linearVec(kvNorm,0,kvBuf,si * stride2D,weights,actKvW,actKvB,D,stride2D,false);
                     job.si = si + 1;
                  }
                  if(timed && (getTimer() - startMs) >= budgetMs) return false;
               }
               // Fair value head -> [loss, draw, win]
               layerNormVec(normBuf,0,tmpD,0,weights,int(off.val_norm_w),int(off.val_norm_b),D);
               linearVec(tmpD,0,tmpD2,0,weights,int(off.val_l1_w),int(off.val_l1_b),D,D,true);
               var valLogits:Vector.<Number> = new Vector.<Number>(3,true);
               linearVec(tmpD2,0,valLogits,0,weights,int(off.val_l2_w),int(off.val_l2_b),D,3,false);
               var vMax:Number = valLogits[0];
               if(valLogits[1] > vMax) vMax = valLogits[1];
               if(valLogits[2] > vMax) vMax = valLogits[2];
               var e0:Number = Math.exp(valLogits[0] - vMax);
               var e1:Number = Math.exp(valLogits[1] - vMax);
               var e2:Number = Math.exp(valLogits[2] - vMax);
               var vSum:Number = e0 + e1 + e2;
               job.pL = e0 / vSum;
               job.pD = e1 / vSum;
               job.pW = e2 / vSum;
               job.winProb = Number(job.pW) + 0.5 * Number(job.pD);
               job.stage = 4;
               job.ai = 0;
               if(timed && (getTimer() - startMs) >= budgetMs) return false;
            }
            else if(stage == 4)
            {
               // Score legal actions one by one (with cached card projections + 4x unrolled cross-attn)
               var legalActions:Array = job.legalActions as Array;
               var actInVec:Vector.<Number> = job.actInVec as Vector.<Number>;
               var cardProjCache:Object = job.cardProjCache;
               var actTok:Vector.<Number> = job.actTok as Vector.<Number>;
               var qVec:Vector.<Number> = job.qVec as Vector.<Number>;
               var xOut:Vector.<Number> = job.xOut as Vector.<Number>;
               var polCat:Vector.<Number> = job.polCat as Vector.<Number>;
               var polNorm:Vector.<Number> = job.polNorm as Vector.<Number>;
               var polOut1:Vector.<Number> = job.polOut1 as Vector.<Number>;
               var logits:Array = job.logits as Array;
               var blunderFlags:Vector.<Boolean> = job.blunderFlags as Vector.<Boolean>;
               var cardEmbOff:int = int(off.card_emb);
               var kindEmbOff:int = int(off.kind_emb);
               var rowEmbOff:int = int(off.row_emb);
               var acpW:int = int(off.action_card_proj_w);
               var acpB:int = int(off.action_card_proj_b);
               var instMap:Object = job.instMap;
               var ownBoardLiveScore:Object = job.ownBoardLiveScore;
               var ownDeckMap:Object = job.ownDeckMap;
               var handList:Array = job.handList as Array;
               var ownScore:Number = Number(job.ownScore);
               var oppScore:Number = Number(job.oppScore);
               var ownLives:int = int(job.ownLives);
               var oppLives:int = int(job.oppLives);
               var oppPassed:Boolean = Boolean(job.oppPassed);
               var ownWinsTie:Boolean = Boolean(job.ownWinsTie);
               var oppWinsTie:Boolean = Boolean(job.oppWinsTie);

               while(int(job.ai) < A)
               {
                  var ai:int = int(job.ai);
                  var act:Object = legalActions[ai];
                  var aKind:int = actionKindId(String(act.kind));
                  var aCardTid:int = -1;
                  if(act.template_id != null) aCardTid = int(act.template_id);
                  else if(act.instance_id != null && instMap.hasOwnProperty(String(act.instance_id))) aCardTid = int(instMap[String(act.instance_id)]);
                  else if(act.instanceId != null && instMap.hasOwnProperty(String(act.instanceId))) aCardTid = int(instMap[String(act.instanceId)]);

                  var aTargId:Object = act.target_instance_id != null ? act.target_instance_id : act.targetInstanceId;
                  var aTargTid:int = (aTargId != null && instMap.hasOwnProperty(String(aTargId))) ? int(instMap[String(aTargId)]) : -1;

                  var cDef:Object = aCardTid >= 0 ? resolveCardDef(aCardTid,vocab,data,liveDefs) : null;
                  var tDef:Object = aTargTid >= 0 ? resolveCardDef(aTargTid,vocab,data,liveDefs) : null;
                  var aCardVid:int = cDef != null ? int(cDef.vid) : 0;
                  var aTargVid:int = tDef != null ? int(tDef.vid) : 0;
                  var aRowId:int = rowIdFromName(act.row);

                  var af:Vector.<Number> = new Vector.<Number>(ACTION_FEAT_DIM,true);
                  if(aKind >= 0 && aKind < 6) af[aKind] = 1.0;

                  var ownDelta:Number = 0.0;
                  var oppDelta:Number = 0.0;
                  var proj:Array = projectActionDelta(
                     act,cDef,job.ownRowsTids as Array,job.oppRowsTids as Array,job.wFlags as Array,
                     job.ownModH as Array,job.oppModH as Array,Boolean(job.ownHalfW),Boolean(job.oppHalfW),
                     Boolean(job.dblSpy),int(job.beforeOwn),int(job.beforeOpp),Boolean(job.pendingNull),vocab,data,liveDefs
                  );
                  if(proj != null)
                  {
                     ownDelta = Number(proj[0]);
                     oppDelta = Number(proj[1]);
                  }
                  else if(cDef != null)
                  {
                     var cTypesA:int = int(cDef.types);
                     var cEffsA:Array = cDef.effects as Array;
                     if(act.kind == "play" && (cTypesA & 256) != 0)
                     {
                        oppDelta = Number(cDef.power);
                     }
                     else if(act.kind == "play" && cTypesA == (32 | 512) && hasEffect(cEffsA,26) && aTargId != null)
                     {
                        if(ownBoardLiveScore.hasOwnProperty(String(aTargId))) ownDelta = -Number(ownBoardLiveScore[String(aTargId)]);
                     }
                  }

                  var netSwing:Number = ownDelta - oppDelta;
                  var ownAfter:Number = ownScore + ownDelta;
                  var oppAfter:Number = oppScore + oppDelta;
                  af[6] = clamp(ownDelta / 30.0,-3.0,3.0);
                  af[7] = clamp(oppDelta / 30.0,-3.0,3.0);
                  af[8] = clamp(netSwing / 30.0,-3.0,3.0);
                  af[9] = ownAfter > oppAfter ? 1.0 : 0.0;
                  af[10] = Math.abs(ownAfter - oppAfter) < 0.5 ? 1.0 : 0.0;
                  var winsRN:Boolean = ownAfter > oppAfter || (Math.abs(ownAfter - oppAfter) < 0.5 && ownWinsTie);
                  var tiesRN:Boolean = Math.abs(ownAfter - oppAfter) < 0.5 && !ownWinsTie && !oppWinsTie;
                  af[11] = (oppPassed && winsRN) ? 1.0 : 0.0;
                  af[12] = (oppPassed && oppLives <= 1 && (winsRN || (tiesRN && ownLives > 1))) ? 1.0 : 0.0;

                  var isSelfOnlyScorch:Boolean = false;
                  var isOppOnlyClear:Boolean = false;
                  if(cDef != null)
                  {
                     var ctA:int = int(cDef.types);
                     var ceA:Array = cDef.effects as Array;
                     var isScA:Boolean = isScorchDef(ctA,ceA);
                     isSelfOnlyScorch = isScA && ownDelta < -0.5 && oppDelta > -0.5;
                     isOppOnlyClear = hasEffect(ceA,30) && oppDelta > ownDelta + 0.5;
                     af[13] = isSelfOnlyScorch ? 1.0 : 0.0;
                     af[14] = isOppOnlyClear ? 1.0 : 0.0;
                     af[15] = Number(cDef.power) / 15.0;
                     af[17] = (ctA & 128) != 0 ? 1.0 : 0.0;
                     af[18] = (ctA & 256) != 0 ? 1.0 : 0.0;
                     af[19] = hasEffect(ceA,33) ? 1.0 : 0.0;
                     af[20] = (ctA == (32 | 512) && hasEffect(ceA,26)) ? 1.0 : 0.0;
                     af[21] = isScA ? 1.0 : 0.0;
                     af[22] = hasEffect(ceA,31) ? 1.0 : 0.0;
                     if(hasEffect(ceA,31) && cDef.summons != null && (cDef.summons as Array).length > 0)
                     {
                        var sums:Array = cDef.summons as Array;
                        var pulls:int = 0;
                        for(j = 0; j < sums.length; j++)
                        {
                           var sk:String = String(sums[j]);
                           if(ownDeckMap.hasOwnProperty(sk)) pulls += int(ownDeckMap[sk]);
                        }
                        if(handList != null)
                        {
                           var aInstId:Object = act.instance_id != null ? act.instance_id : act.instanceId;
                           for(j = 0; j < handList.length; j++)
                           {
                              if(aInstId != null && handList[j].instance_id == aInstId) continue;
                              if(sums.indexOf(int(handList[j].template_id)) >= 0) pulls++;
                           }
                        }
                        af[23] = Number(pulls) / 4.0;
                     }
                  }
                  if(tDef != null) af[16] = Number(tDef.power) / 15.0;

                  // Anti-clown blunder detection for Easy/Normal calibrated sampling
                  blunderFlags[ai] = isSelfOnlyScorch || isOppOnlyClear;
                  if(aKind != 0 && !blunderFlags[ai] && (netSwing > 0.5 || winsRN || af[18] > 0.5 || af[19] > 0.5 || af[22] > 0.5))
                  {
                     job.hasPositivePlay = true;
                  }

                  var kClamped:int = aKind < 0 ? 0 : (aKind > 7 ? 7 : aKind);
                  var rClamped:int = aRowId < 0 ? 0 : (aRowId > 3 ? 3 : aRowId);
                  for(j = 0; j < 32; j++) actInVec[j] = weights[kindEmbOff + kClamped * 32 + j];
                  var cKey:String = String(aCardVid);
                  var cProj:Vector.<Number> = cardProjCache[cKey] as Vector.<Number>;
                  if(cProj == null)
                  {
                     cProj = new Vector.<Number>(64,true);
                     linearVec(weights,cardEmbOff + aCardVid * D,cProj,0,weights,acpW,acpB,D,64,false);
                     cardProjCache[cKey] = cProj;
                  }
                  var tKey:String = String(aTargVid);
                  var tProj:Vector.<Number> = cardProjCache[tKey] as Vector.<Number>;
                  if(tProj == null)
                  {
                     tProj = new Vector.<Number>(64,true);
                     linearVec(weights,cardEmbOff + aTargVid * D,tProj,0,weights,acpW,acpB,D,64,false);
                     cardProjCache[tKey] = tProj;
                  }
                  for(j = 0; j < 64; j++)
                  {
                     actInVec[32 + j] = cProj[j];
                     actInVec[96 + j] = tProj[j];
                  }
                  for(j = 0; j < 16; j++) actInVec[160 + j] = weights[rowEmbOff + rClamped * 16 + j];
                  for(j = 0; j < 24; j++) actInVec[176 + j] = af[j];

                  linearVec(actInVec,0,tmpD,0,weights,int(off.action_in_0_w),int(off.action_in_0_b),200,D,true);
                  linearVec(tmpD,0,actTok,0,weights,int(off.action_in_2_w),int(off.action_in_2_b),D,D,false);

                  layerNormVec(actTok,0,tmpD,0,weights,int(off.act_norm_q_w),int(off.act_norm_q_b),D);
                  linearVec(tmpD,0,qVec,0,weights,int(off.act_q_w),int(off.act_q_b),D,D,false);
                  for(h = 0; h < H; h++)
                  {
                     hOff = h * Dh;
                     hBias = hbOff >= 0 ? weights[hbOff + h] : 0.0;
                     useHBias = hbOff >= 0 && hBias != 0.0;
                     maxSc = -1e30;
                     kBase = hOff;
                     for(sj = 0; sj < S; sj++)
                     {
                        dot = 0.0;
                        d = 0;
                        while(d < dhEnd8)
                        {
                           dot += qVec[hOff + d] * kvBuf[kBase + d]
                                + qVec[hOff + d + 1] * kvBuf[kBase + d + 1]
                                + qVec[hOff + d + 2] * kvBuf[kBase + d + 2]
                                + qVec[hOff + d + 3] * kvBuf[kBase + d + 3]
                                + qVec[hOff + d + 4] * kvBuf[kBase + d + 4]
                                + qVec[hOff + d + 5] * kvBuf[kBase + d + 5]
                                + qVec[hOff + d + 6] * kvBuf[kBase + d + 6]
                                + qVec[hOff + d + 7] * kvBuf[kBase + d + 7];
                           d += 8;
                        }
                        while(d < Dh)
                        {
                           dot += qVec[hOff + d] * kvBuf[kBase + d];
                           d++;
                        }
                        sc = dot * scale + (useHBias && isHistTok[sj] ? hBias : 0.0);
                        attnScores[sj] = sc;
                        if(sc > maxSc) maxSc = sc;
                        kBase += stride2D;
                     }
                     expSum = 0.0;
                     for(sj = 0; sj < S; sj++)
                     {
                        diffSc = attnScores[sj] - maxSc;
                        eVal = diffSc < -16.0 ? 0.0 : Math.exp(diffSc);
                        attnScores[sj] = eVal;
                        expSum += eVal;
                     }
                     invExp = 1.0 / expSum;
                     for(d = 0; d < Dh; d++) xOut[hOff + d] = 0.0;
                     vBase = D + hOff;
                     for(sj = 0; sj < S; sj++)
                     {
                        prob = attnScores[sj] * invExp;
                        if(prob > 1e-6)
                        {
                           d = 0;
                           while(d < dhEnd8)
                           {
                              xOut[hOff + d] += prob * kvBuf[vBase + d];
                              xOut[hOff + d + 1] += prob * kvBuf[vBase + d + 1];
                              xOut[hOff + d + 2] += prob * kvBuf[vBase + d + 2];
                              xOut[hOff + d + 3] += prob * kvBuf[vBase + d + 3];
                              xOut[hOff + d + 4] += prob * kvBuf[vBase + d + 4];
                              xOut[hOff + d + 5] += prob * kvBuf[vBase + d + 5];
                              xOut[hOff + d + 6] += prob * kvBuf[vBase + d + 6];
                              xOut[hOff + d + 7] += prob * kvBuf[vBase + d + 7];
                              d += 8;
                           }
                           while(d < Dh)
                           {
                              xOut[hOff + d] += prob * kvBuf[vBase + d];
                              d++;
                           }
                        }
                        vBase += stride2D;
                     }
                  }
                  linearVecAdd(xOut,0,actTok,0,weights,int(off.act_out_w),int(off.act_out_b),D,D);

                  for(j = 0; j < D; j++)
                  {
                     polCat[j] = normBuf[j];
                     polCat[D + j] = actTok[j];
                  }
                  layerNormVec(polCat,0,polNorm,0,weights,int(off.policy_norm_w),int(off.policy_norm_b),stride2D);
                  linearVec(polNorm,0,tmpD,0,weights,int(off.policy_l1_w),int(off.policy_l1_b),stride2D,D,true);
                  linearVec(tmpD,0,polOut1,0,weights,int(off.policy_l2_w),int(off.policy_l2_b),D,1,false);
                  logits.push(polOut1[0]);

                  job.ai = ai + 1;
                  if(timed && (getTimer() - startMs) >= budgetMs) return false;
               }
               job.stage = 5;
            }
            else
            {
               // Stage 5: Action selection (Hard argmax OR calibrated blunder-guarded sampling)
               var selLogits:Array = job.logits as Array;
               var temp:Number = Number(job.temperature);
               var actionUniforms:Array = job.actionUniforms as Array;
               var maxDrop:Number = Number(job.maxLogitDrop);
               var useGuard:Boolean = Boolean(job.blunderGuard);
               var passBiasVal:Number = Number(job.passBias);
               var selLegal:Array = job.legalActions as Array;
               var bFlags:Vector.<Boolean> = job.blunderFlags as Vector.<Boolean>;
               var bestIdx:int = 0;

               if(temp <= 0.0 || A <= 1)
               {
                  var bestL:Number = Number(selLogits[0]);
                  for(ai = 1; ai < A; ai++)
                  {
                     if(Number(selLogits[ai]) > bestL)
                     {
                        bestL = Number(selLogits[ai]);
                        bestIdx = ai;
                     }
                  }
               }
               else
               {
                  // Flag suicidal must-win Pass (ownLives==1, trailing/losing tie, and a constructive play exists)
                  var mustWinLosing:Boolean = int(job.ownLives) <= 1 && (
                     Number(job.ownScore) < Number(job.oppScore) ||
                     (Number(job.ownScore) == Number(job.oppScore) && Boolean(job.oppWinsTie))
                  );
                  var eligible:Vector.<Boolean> = new Vector.<Boolean>(A,true);
                  var eligibleCount:int = 0;
                  for(ai = 0; ai < A; ai++)
                  {
                     var isBad:Boolean = false;
                     if(useGuard)
                     {
                        if(bFlags[ai]) isBad = true;
                        else if(mustWinLosing && Boolean(job.hasPositivePlay) && selLegal[ai].kind == "pass") isBad = true;
                     }
                     eligible[ai] = !isBad;
                     if(!isBad) eligibleCount++;
                  }
                  if(eligibleCount == 0)
                  {
                     for(ai = 0; ai < A; ai++) eligible[ai] = true;
                  }

                  var adjLogits:Vector.<Number> = new Vector.<Number>(A,true);
                  var maxL:Number = -1e30;
                  for(ai = 0; ai < A; ai++)
                  {
                     var al:Number = Number(selLogits[ai]);
                     if(passBiasVal != 0.0 && selLegal[ai].kind == "pass") al += passBiasVal;
                     adjLogits[ai] = al;
                     if(eligible[ai] && al > maxL) maxL = al;
                  }

                  var probs:Array = [];
                  var pSum:Number = 0.0;
                  for(ai = 0; ai < A; ai++)
                  {
                     var pe:Number = 0.0;
                     if(eligible[ai])
                     {
                        var diffL:Number = adjLogits[ai] - maxL;
                        if(maxDrop <= 0.0 || diffL >= -maxDrop)
                        {
                           pe = Math.exp(diffL / temp);
                        }
                     }
                     probs.push(pe);
                     pSum += pe;
                  }
                  var u:Number = (actionUniforms != null && actionUniforms.length > 0) ? Number(actionUniforms[0]) : Math.random();
                  var target:Number = u * pSum;
                  var acc:Number = 0.0;
                  bestIdx = A - 1;
                  for(ai = 0; ai < A; ai++)
                  {
                     acc += Number(probs[ai]);
                     if(acc >= target && Number(probs[ai]) > 0.0)
                     {
                        bestIdx = ai;
                        break;
                     }
                  }
               }

               job.result = {
                  chosen_index:bestIdx,
                  chosen_action:(job.legalActions as Array)[bestIdx],
                  logits:selLogits,
                  value:Number(job.winProb),
                  wdl:[Number(job.pL),Number(job.pD),Number(job.pW)]
               };
               job.done = true;
               return true;
            }
         }
         return true;
      }
}
