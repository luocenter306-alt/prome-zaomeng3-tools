package
{
   import flash.display.GradientType;
   import flash.display.Graphics;
   import flash.display.Shape;
   import flash.display.SimpleButton;
   import flash.display.Sprite;
   import flash.display.Stage;
   import flash.events.Event;
   import flash.events.MouseEvent;
   import flash.events.KeyboardEvent;
   import flash.text.TextFieldType;
   import flash.filters.GlowFilter;
   import flash.geom.Matrix;
   import flash.text.TextField;
   import flash.text.TextFormat;
   import flash.text.TextFormatAlign;

   public final class PromeAssistant extends Sprite
   {
      private static const W:int = 294;
      private static const ORB_MARGIN:int = 18;
      private static const DRAG_THRESHOLD:int = 4;
      private var panelHeight:int = 266;
      private static const GOLD:uint = 0xffdc93;
      private static const INK:uint = 0xe8f6f3;
      private static const SECTIONS:Array = ["战斗", "宠物", "点券", "装备", "道具", "进度"];
      private var actions:PromeActions;
      private var sheet:Sprite;
      private var floating:SimpleButton;
      private var dragStage:Stage;
      private var downX:Number;
      private var downY:Number;
      private var originX:Number;
      private var originY:Number;
      private var dragged:Boolean = false;
      private var content:Sprite;
      private var feedback:TextField;
      private var current:int = 0;
      private var petMode:int = 0;
      private var selectedPet:Object;
      private var confirmSkill:Boolean;
      private var petGearQuery:String="";
      private var petGearChoices:Sprite;
      private var rolledGear:Object;
      private var choice:int = 0;
      private var equipMode:int = 0;
      private var itemGroup:String = "materials";
      private var itemFilter:String;
      private var items:PromeItems;

      public function PromeAssistant(actions:PromeActions)
      {
         this.actions = actions;
         items = new PromeItems(actions, addChoice, word, report);
         addEventListener(Event.ADDED_TO_STAGE, added);
      }

      private function added(e:Event) : void
      {
         removeEventListener(Event.ADDED_TO_STAGE, added);
         sheet = new Sprite();
         sheet.visible = false;
         addChild(sheet);
         content = new Sprite();
         floating = new SimpleButton(orb(0), orb(1), orb(2), roundHit());
         floating.name = "promeEntry";
         floating.scaleX = floating.scaleY = 0.5;
         floating.x = stage.stageWidth - ORB_MARGIN;
         floating.y = Math.round(stage.stageHeight * 0.71);
         floating.addEventListener(MouseEvent.MOUSE_DOWN, beginDrag);
         addEventListener(Event.REMOVED_FROM_STAGE, endDrag);
         floating.addEventListener(MouseEvent.CLICK, toggle);
         addChild(floating);
         stage.addEventListener(Event.RESIZE, layout);
         layout();
      }

      private function layout(e:Event = null) : void
      {
         if (!stage) return;
         floating.x = bounded(floating.x, ORB_MARGIN, stage.stageWidth - ORB_MARGIN);
         floating.y = bounded(floating.y, ORB_MARGIN, stage.stageHeight - ORB_MARGIN);
         var left:Number = floating.x - W - ORB_MARGIN - 4;
         var right:Number = floating.x + ORB_MARGIN + 4;
         var availableLeft:Number = floating.x;
         var availableRight:Number = stage.stageWidth - floating.x;
         sheet.x = bounded(availableLeft >= W + ORB_MARGIN + 12 || availableLeft >= availableRight
            ? left : right, 8, stage.stageWidth - W - 8);
         sheet.y = bounded(floating.y - panelHeight / 2, 8, stage.stageHeight - panelHeight - 8);
      }

      private function bounded(value:Number, min:Number, max:Number) : Number
      {
         return Math.max(min, Math.min(value, max));
      }

      private function beginDrag(e:MouseEvent) : void
      {
         if (!stage) return;
         endDrag();
         dragStage = stage;
         dragged = false;
         downX = e.stageX; downY = e.stageY;
         originX = floating.x; originY = floating.y;
         dragStage.addEventListener(MouseEvent.MOUSE_MOVE, moveDrag, true);
         dragStage.addEventListener(MouseEvent.MOUSE_UP, endDrag, true);
         dragStage.addEventListener(Event.MOUSE_LEAVE, endDrag);
      }

      private function moveDrag(e:MouseEvent) : void
      {
         var dx:Number = e.stageX - downX;
         var dy:Number = e.stageY - downY;
         if (!dragged && dx * dx + dy * dy < DRAG_THRESHOLD * DRAG_THRESHOLD) return;
         dragged = true;
         floating.x = originX + dx;
         floating.y = originY + dy;
         layout();
         e.updateAfterEvent();
      }

      private function endDrag(e:Event = null) : void
      {
         if (!dragStage) return;
         dragStage.removeEventListener(MouseEvent.MOUSE_MOVE, moveDrag, true);
         dragStage.removeEventListener(MouseEvent.MOUSE_UP, endDrag, true);
         dragStage.removeEventListener(Event.MOUSE_LEAVE, endDrag);
         dragStage = null;
      }

      public function dismiss() : void
      {
         if (sheet) sheet.visible = false;
      }

      private function toggle(e:MouseEvent) : void
      {
         if (dragged) { dragged = false; return; }
         if (sheet.visible) { dismiss(); return; }
         open();
      }

      public function open(location:String = null) : void
      {
         if (location != null)
         {
            current = 4;
            itemGroup = "drops";
            itemFilter = location;
         }
         sheet.visible = true;
         draw();
      }

      private function orb(state:int) : Sprite
      {
         var face:Sprite = new Sprite();
         var g:Graphics = face.graphics;
         g.lineStyle(1, 0x6fcec9, state == 1 ? 1 : 0.76);
         g.drawCircle(0, 0, 28);
         var matrix:Matrix = new Matrix();
         matrix.createGradientBox(52, 52, Math.PI / 2, -26, -26);
         g.lineStyle(1, 0xd7b66b, 0.94);
         g.beginGradientFill(GradientType.LINEAR,
            state == 1 ? [0x296965, 0x102e3c] : [0x204a55, 0x0a242e],
            [0.92, 0.88], [0, 255], matrix);
         g.drawCircle(0, state == 2 ? 1 : 0, 25);
         g.endFill();
         g.lineStyle(1, 0xb1e3d9, 0.5);
         g.drawEllipse(-16, -21, 32, 13);
         g.lineStyle(0, 0, 0);
         g.beginFill(0xd8f9f3, 0.06);
         g.drawEllipse(-18, -21, 36, 17);
         g.endFill();
         face.addChild(word("Prome", -25, -11, 50, 23, 14, GOLD, true, true, "Georgia"));
         face.filters = [new GlowFilter(0x48b9af, 0.46, 9, 9, 1, 1)];
         return face;
      }

      private function roundHit() : Shape
      {
         var hit:Shape = new Shape();
         hit.graphics.beginFill(0xffffff);
         hit.graphics.drawCircle(0, 0, 29);
         hit.graphics.endFill();
         return hit;
      }

      private function draw() : void
      {
         panelHeight = current == 1 && petMode == 1 ? 450 : current == 1 && petMode == 2 ? 324 : current == 5 ? 322 : current == 3 && equipMode == 1 ? 384 : current == 4 ? 356 : 306;
         layout();
         while (sheet.numChildren) sheet.removeChildAt(0);
         var g:Graphics = sheet.graphics;
         g.clear();
         var matrix:Matrix = new Matrix();
         matrix.createGradientBox(W, panelHeight, Math.PI / 2, 0, 0);
         g.lineStyle(1, 0xe1bf77, 0.9);
         g.beginGradientFill(GradientType.LINEAR, [0x1a3642, 0x0b2029], [0.86, 0.82], [0, 255], matrix);
         g.drawRoundRect(0, 0, W, panelHeight, 14);
         g.endFill();
         g.lineStyle(1, 0xbadbd5, 0.16);
         g.drawRoundRect(3, 3, W - 6, panelHeight - 6, 11);
         line(g, 13, 38, W - 13, 38);
         line(g, 68, 46, 68, panelHeight - 14);
         sheet.addChild(word("Prome 游戏助手", 14, 8, 255, 26, 15, GOLD, true));
         for (var i:int = 0; i < SECTIONS.length; i++)
         {
            var index:int = i;
            addChoice(sheet, SECTIONS[i], 10, 49 + i * 40, 53, 31,
               selectSection(index), index == current);
         }
         while (content.numChildren) content.removeChildAt(0);
         sheet.addChild(content);
         feedback = word("", 80, panelHeight - 30, 205, 28, 11, 0xaedde0);
         feedback.multiline = true;
         feedback.wordWrap = true;
         sheet.addChild(feedback);
         renderSection();
      }

      private function selectSection(i:int) : Function
      {
         return function():void {
            if (i == 4 && current != 4) itemGroup = "materials";
            current = i; choice = 0; draw();
         };
      }

      private function renderSection() : void
      {
         while (content.numChildren) content.removeChildAt(0);
         const save:Boolean = actions.hasSave();
         if (current == 0)
         {
            content.addChild(word("物品掉落率", 82, 57, 198, 24, 14, INK, true));
            addChoice(content, actions.boosted ? "100% · 已开启" : "开启 100% 掉落", 82, 91, 191, 31,
               function():void {
                  actions.setBoost(!actions.boosted);
                  if (actions.boosted) addEventListener(Event.ENTER_FRAME, refreshDrops);
                  else removeEventListener(Event.ENTER_FRAME, refreshDrops);
                  renderSection();
               }, actions.boosted, save);
         }
         else if (current == 1)
         {
            petTabs(save);
         }
         else if (current == 2)
         {
            content.addChild(word("点券  " + actions.balance(), 82, 58, 195, 28, 17, GOLD, true));
            addChoice(content, "设为 99999", 82, 101, 192, 31, function():void { perform(actions.grantPoints); }, true, save);
         }
         else if (current == 3)
         {
            addChoice(content,"强化",82,50,59,28,function():void { equipMode=0; choice=0; draw(); },equipMode==0);
            addChoice(content,"添加装备",148,50,59,28,function():void { equipMode=1; draw(); },equipMode==1);
            addChoice(content,"法宝编辑",214,50,60,28,function():void { equipMode=2; choice=0; draw(); },equipMode==2);
            if (equipMode == 2) { magicEditor(); return; }
            if (equipMode == 1)
            {
               showItems("gear",84);
               return;
            }
            var item:Object = pick(actions.equipment(),
               function(eq:Object):String { return eq.ename + "  +" + eq.getStrengthValue(); }, "无可强化装备", 90);
            addChoice(content, "强化 +1 · 100%", 82, 146, 192, 31,
               function():void { perform(function():String { return actions.strengthen(item); }); },
               true, item != null && item.getStrengthValue() < 7);
         }
         else if (current == 5)
         {
            if (save) progressEditor(); else report("进入角色存档后可用");
            return;
         }
         else
         {
            showItems(itemGroup,53,itemFilter);
            itemFilter = null;
            return;
         }
         if (!save) feedback.text = "进入角色存档后可用";
         else feedback.text = "";
      }

      private function petTabs(save:Boolean) : void
      {
         addChoice(content,"获取",82,52,59,28,petTab(0),petMode==0);
         addChoice(content,"培养",148,52,59,28,petTab(1),petMode==1);
         addChoice(content,"宠物装备",214,52,60,28,petTab(2),petMode==2);
         if (petMode == 0)
         {
            var entry:Object = pick(PromeActions.PETS,function(p:Object):String {return p[1];},"无可选宠物",94);
            addChoice(content,"获取宠物",82,154,192,31,
               function():void {perform(function():String {return actions.acquire(entry[0]);});},true,save && entry != null);
         }
         else if (petMode == 1) petEditor();
         else petGearEditor();
      }

      private function petTab(mode:int) : Function
      {
         return function():void {
            petMode=mode; choice=0; selectedPet=null; confirmSkill=false; petGearQuery=""; rolledGear=null; draw();
         };
      }

      private function petEditor() : void
      {
         var pet:Object=pick(actions.ownedPets(),function(p:Object):String { return p.getPetChinaName(); },"没有已获取的宠物",92);
         if (!pet) return;
         if (pet !== selectedPet) { selectedPet=pet; confirmSkill=false; }
         var inputs:Object={};
         inputs.level=field("等级",pet.getLevel(),82,145,190);
         inputs.points=field("潜力点",pet.getpotential(),82,174,92);
         inputs.progress=field("潜力进度",pet.getpotentiallimit(),181,174,93);
         for (var i:int=0; i<PromeActions.PET_FIELDS.length; i++)
         {
            var row:Array=PromeActions.PET_FIELDS[i];
            inputs[row[1]]=field(row[0],pet["get"+row[1]](true),82+(i%2)*99,205+int(i/2)*29,92);
         }
         addChoice(content,"资质填满",82,326,90,26,function():void {
            for each(var item:Array in PromeActions.PET_FIELDS) inputs[item[1]].text=String(actions.petLimit(pet,item));
         });
         addChoice(content,"保存培养",181,326,93,26,function():void {
            perform(function():String {
               var values:Object={};
               for (var key:String in inputs) values[key]=readNumber(inputs[key]);
               return actions.editPet(pet,values);
            });
         },true);
         addChoice(content,confirmSkill?"确认替换原技能":"重抽已有技能",82,358,192,26,function():void {
            if (!confirmSkill) {confirmSkill=true; renderSection(); report("重抽会替换已有技能"); return;}
            confirmSkill=false;
            perform(function():String {return actions.refreshPetSkills(pet);});
         });
         content.addChild(word("可升级至 "+actions.petLevelLimit()+" 级",82,390,192,22,11,0xaedde0));
      }

      private function petGearEditor() : void
      {
         var search:TextField=field("搜索",petGearQuery,82,91,192,false);
         search.addEventListener(Event.CHANGE,function(e:Event):void {
            petGearQuery=search.text; choice=0; rolledGear=null; updatePetGearChoices();
         });
         petGearChoices = new Sprite();
         content.addChild(petGearChoices);
         updatePetGearChoices();
      }

      private function updatePetGearChoices() : void
      {
         if (!petGearChoices) return;
         while (petGearChoices.numChildren) petGearChoices.removeChildAt(0);
         var query:String=petGearQuery.toLowerCase();
         var list:Array=actions.petGear().filter(function(t:Object,i:int,a:Array):Boolean {
            return !query || t.name.indexOf(query)>=0 || t.code.toLowerCase().indexOf(query)>=0 || t.quality.indexOf(query)>=0;
         });
         if (!list.length)
         {
            petGearChoices.addChild(word("没有匹配的宠物装备",82,126,192,26,12,INK)); return;
         }
         choice=Math.max(0,Math.min(choice,list.length-1));
         addChoice(petGearChoices,"‹",82,126,27,28,function():void {choice--; rolledGear=null; updatePetGearChoices();},false,choice>0);
         addChoice(petGearChoices,"›",247,126,27,28,function():void {choice++; rolledGear=null; updatePetGearChoices();},false,choice+1<list.length);
         var entry:Object=list[choice];
         var template:Object=rolledGear || actions.rollPetGear(entry.code);
         rolledGear=template;
         petGearChoices.addChild(word(entry.name+" · "+entry.quality,110,130,136,22,12,INK,true,true));
         petGearChoices.addChild(word((choice+1)+" / "+list.length,110,156,136,20,11,0xc7e8e2,false,true));
         petGearChoices.addChild(word("生命 "+template.getehp(true)+"   攻击 "+template.geteatt(true)+"   防御 "+template.getedef(true),
            82,181,192,22,11,0xc7e8e2));
         addChoice(petGearChoices,"刷新属性",82,222,90,28,function():void {
            try {rolledGear=actions.rollPetGear(template.getFillName()); updatePetGearChoices();}
            catch (error:Error) {report(error.message);}
         });
         addChoice(petGearChoices,"加入宠装栏",181,222,93,28,function():void {
            perform(function():String {return actions.addPetGear(template);});
         },true);
      }

      private function magicEditor() : void
      {
         var item:Object=pick(actions.magicWeapons(),function(t:Object):String {return t.ename;},"没有可编辑的法宝",92);
         if (!item) return;
         var rate:TextField=field("成长率",item.getEUpdata(),82,147,192);
         var wx:TextField=field("五行",item.getWX().replace(/\s+/g,""),82,181,192,false);
         addChoice(content,"保存法宝",82,221,192,29,function():void {
            perform(function():String {
               var value:String=wx.text.replace(/\s+/g,"");
               if (!/^[金木水火土]+$/.test(value)) throw new Error("请输入金木水火土中的一项或多项");
               return actions.editMagic(item,readNumber(rate),{jin:value.indexOf("金")!=-1,mu:value.indexOf("木")!=-1,
                  shui:value.indexOf("水")!=-1,huo:value.indexOf("火")!=-1,tu:value.indexOf("土")!=-1});
            });
         },true);
      }

      private function progressEditor() : void
      {
         var souls:TextField=field("灵魂",actions.soul(),82,56,192);
         var vip:TextField=field("VIP",actions.vip(),82,87,192);
         addChoice(content,"保存灵魂与 VIP",82,123,192,27,function():void {
            perform(function():String {return actions.editProfile(readNumber(souls),readNumber(vip));});
         },true);
         content.addChild(word("主线地图",82,164,192,22,13,GOLD,true));
         var progress:int=actions.checkpoint();
         var options:Array=PromeActions.CHECKPOINTS.slice(progress);
         var point:Object=pick(options,function(row:Object):String {return row[0];},"无关卡",191);
         addChoice(content,"开放至所选关卡",82,244,192,26,function():void {
            perform(function():String {return actions.unlock(progress+choice);});
         },true,point!=null);
      }

      private function field(label:String,value:*,x:int,y:int,w:int,numeric:Boolean=true) : TextField
      {
         var labelWidth:int=w<100?48:64;
         content.addChild(word(label,x,y+1,labelWidth,23,11,INK));
         var input:TextField=new TextField();
         input.type=TextFieldType.INPUT;
         input.defaultTextFormat=new TextFormat("Microsoft YaHei",12,INK);
         input.x=x+labelWidth; input.y=y; input.width=w-labelWidth; input.height=22;
         input.background=true; input.backgroundColor=0x172d34;
         input.border=true; input.borderColor=0x759b94;
         input.text=String(value);
         if (numeric) {input.restrict="0-9."; input.maxChars=11;}
         else input.maxChars=36;
         input.addEventListener(KeyboardEvent.KEY_DOWN,stopFieldKey);
         input.addEventListener(KeyboardEvent.KEY_UP,stopFieldKey);
         content.addChild(input);
         return input;
      }

      private function readNumber(input:TextField) : Number
      {
         if (input.text.length==0) throw new Error("请填写数值");
         return Number(input.text);
      }

      private function stopFieldKey(e:KeyboardEvent) : void { e.stopPropagation(); }


      private function showItems(group:String, y:int, filter:String = null) : void
      {
         feedback.text = "";
         if (!actions.hasSave())
         {
            report("进入角色存档后可用");
            return;
         }
         items.x = 82; items.y = y;
         content.addChild(items);
         items.show(group,filter);
      }

      private function report(message:String) : void { feedback.text = message; }

      private function pick(values:Array, nameFor:Function, empty:String, y:int) : Object
      {
         if (values.length == 0)
         {
            content.addChild(word(empty, 82, y, 192, 26, 13, INK));
            return null;
         }
         choice = Math.max(0, Math.min(choice, values.length - 1));
         addChoice(content, "‹", 82, y, 28, 29, function():void { choice--; renderSection(); }, false, choice > 0);
         addChoice(content, "›", 246, y, 28, 29, function():void { choice++; renderSection(); }, false, choice + 1 < values.length);
         content.addChild(word(nameFor(values[choice]), 110, y + 4, 136, 24, 13, INK, true, true));
         content.addChild(word((choice + 1) + " / " + values.length, 111, y + 31, 134, 17, 10, 0xafd6d3, false, true));
         return values[choice];
      }

      private function perform(action:Function) : void
      {
         try
         {
            var result:String = action();
            renderSection();
            feedback.text = result;
         }
         catch (error:Error)
         {
            feedback.text = error.message;
         }
      }

      private function refreshDrops(e:Event) : void
      {
         actions.updateDrops();
         if (!actions.boosted) removeEventListener(Event.ENTER_FRAME, refreshDrops);
      }

      private function addChoice(parent:Sprite, label:String, x:int, y:int, w:int, h:int,
                                 run:Function, selected:Boolean = false, enabled:Boolean = true) : void
      {
         var button:SimpleButton = new SimpleButton(
            face(label,w,h,selected,0,enabled), face(label,w,h,selected,1,enabled),
            face(label,w,h,selected,2,enabled), face("",w,h,false,1,true));
         button.x=x; button.y=y; button.enabled=enabled; button.useHandCursor=enabled;
         if (enabled) button.addEventListener(MouseEvent.CLICK, function(e:MouseEvent):void { run(); });
         parent.addChild(button);
      }

      private function face(value:String, w:int, h:int, selected:Boolean, state:int, enabled:Boolean) : Sprite
      {
         var s:Sprite = new Sprite();
         s.graphics.beginFill(state == 2 ? 0x1d525c : 0x508691, selected || state > 0 ? 0.38 : 0.04);
         s.graphics.lineStyle(1, selected ? 0xdcb771 : 0x71aaa8, selected ? 0.7 : 0.26);
         s.graphics.drawRoundRect(0,0,w,h,7);
         s.graphics.endFill();
         s.addChild(word(value, 2, Math.floor((h - 19) / 2), w-4, 21, 12,
                         enabled ? (selected ? GOLD : INK) : 0x8aadaa, selected, true));
         return s;
      }

      private function line(g:Graphics, x:int, y:int, x2:int, y2:int) : void
      {
         g.lineStyle(1, 0xb5c9af, 0.32);
         g.moveTo(x,y); g.lineTo(x2,y2);
      }

      private function word(value:String, x:int, y:int, w:int, h:int, size:int, color:uint,
                            bold:Boolean=false, center:Boolean=false, font:String="Microsoft YaHei") : TextField
      {
         var t:TextField = new TextField();
         t.defaultTextFormat = new TextFormat(font,size,color,bold,null,null,null,null,
            center ? TextFormatAlign.CENTER : TextFormatAlign.LEFT);
         t.x=x; t.y=y; t.width=w; t.height=h;
         t.selectable=false; t.mouseEnabled=false; t.text=value;
         return t;
      }
   }
}
