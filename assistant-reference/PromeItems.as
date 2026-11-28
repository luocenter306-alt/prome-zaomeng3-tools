package
{
   import flash.display.Sprite;
   import flash.events.Event;
   import flash.events.KeyboardEvent;
   import flash.text.TextField;
   import flash.text.TextFieldType;
   import flash.text.TextFormat;

   public final class PromeItems extends Sprite
   {
      private static const FIELDS:Array = [
         ["eatt","攻击","geteatt",true], ["edef","防御","getedef",true],
         ["ehp","生命","getehp",true], ["emp","魔法","getemp",true],
         ["ecrit","暴击","getecrit",false], ["emiss","闪避","getemiss",false],
         ["eahp","回血","geteahp",true], ["eamp","回蓝","geteamp",true],
         ["eatblood","吸血","geteatblood",false], ["magicdef","魔抗","getmagicdef",false],
         ["deephit","穿透","getdeephit",false], ["num","数量",null,true]
      ];
      private static const CATEGORIES:Array = [
         ["","全部装备"], ["zbwq","武器"], ["zbfj","防具"], ["zbsp","饰品"],
         ["zbfb","法宝"], ["zbsz","时装"], ["zbtx","头衔"], ["zbcb","翅膀"]
      ];
      private static const ROLES:Array = ["全部", "通用", "悟空", "唐僧", "八戒", "沙僧"];
      private var actions:PromeActions;
      private var button:Function;
      private var word:Function;
      private var report:Function;
      private var group:String = "";
      private var query:String = "";
      private var category:int = 0;
      private var roleIndex:int = 0;
      private var page:int = 0;
      private var selected:Object;
      private var results:Sprite = new Sprite();
      private var fields:Object;

      public function PromeItems(actions:PromeActions, button:Function, word:Function, report:Function)
      {
         this.actions=actions; this.button=button; this.word=word; this.report=report;
      }

      public function show(next:String, filter:String = null) : void
      {
         if (next != group || filter != null)
         {
            group=next; query=filter || ""; category=0; roleIndex=0; page=0; selected=null;
         }
         draw();
      }

      private function draw() : void
      {
         while (numChildren) removeChildAt(0);
         if (selected != null)
         {
            drawEdit();
            return;
         }
         addChild(word("搜索",0,2,34,21,12,0xc7e8e2));
         var search:TextField = input(query, 35, 0, 157, 23);
         search.name = "promeItemSearch";
         search.maxChars = 48;
         search.addEventListener(Event.CHANGE,function(e:Event):void { query=search.text; page=0; drawResults(); });
         addChild(search);
         if (group == "gear")
         {
            for (var i:int=0; i<ROLES.length; i++)
            {
               button(this, ROLES[i], i*32, 29, 31, 24, selectRole(i), i == roleIndex);
               getChildAt(numChildren - 1).name = "promeRole" + i;
            }
            button(this,"‹",0,59,27,24,function():void { category=(category+CATEGORIES.length-1)%CATEGORIES.length; page=0; draw(); });
            addChild(word(CATEGORIES[category][1],28,62,136,21,12,0xffdc93,true,true));
            button(this,"›",165,59,27,24,function():void { category=(category+1)%CATEGORIES.length; page=0; draw(); });
         }
         else if (group == "drops")
         {
            addChild(word("关卡掉落",0,33,130,20,12,0xffdc93,true));
         }
         else addChild(word("道具与材料",0,33,192,21,12,0xffdc93,true));
         addChild(results);
         drawResults();
      }

      private function drawResults() : void
      {
         while (results.numChildren) results.removeChildAt(0);
         var gear:Boolean = group == "gear";
         var role:String = !gear || roleIndex == 0 ? null : roleIndex == 1 ? "" : ROLES[roleIndex];
         var list:Array = actions.findItems(group, gear ? CATEGORIES[category][0] : "", query, role);
         var offset:int = gear ? 29 : 0;
         var last:int = Math.max(0,Math.ceil(list.length / 4) - 1);
         page = Math.min(last,page);
         if (!list.length) results.addChild(word("没有匹配的物品",0,64+offset,192,22,12,0xc7e8e2));
         for (var i:int=page*4; i<Math.min(list.length,page*4+4); i++)
         {
            button(results,list[i].name,0,60+offset+(i-page*4)*28,192,25,selectItem(list[i]));
         }
         button(results,"‹",0,176+offset,27,25,function():void { page--; drawResults(); },false,page>0);
         button(results,"›",165,176+offset,27,25,function():void { page++; drawResults(); },false,page<last);
         results.addChild(word((page+1)+" / "+(last+1),29,179+offset,134,22,11,0xc7e8e2,false,true));
      }

      private function selectRole(index:int) : Function
      {
         return function():void {
            if (index == roleIndex) return;
            roleIndex = index;
            page = 0;
            draw();
         };
      }

      private function selectItem(item:Object) : Function
      {
         return function():void { selected=item; draw(); };
      }

      private function drawEdit() : void
      {
         button(this,"返回",0,0,46,23,function():void { selected=null; report(""); draw(); });
         var title:TextField = word(selected.name,50,2,142,25,12,0xffdc93,true);
         addChild(title);
         if (selected.location) addChild(word(selected.location,0,27,192,19,11,0xacddd8));
         if (selected.recipe)
         {
            var recipe:TextField = word(selected.recipe,0,27,192,36,10,0xacddd8);
            recipe.multiline=true; recipe.wordWrap=true; addChild(recipe);
         }
         fields={};
         const stack:Boolean = selected.type == "wpqhs" || selected.type == "zbwp";
         var list:Array=stack ? [FIELDS[FIELDS.length-1]] : FIELDS;
         for(var i:int=0; i<list.length; i++)
         {
            var spec:Array=list[i];
            var x:int=(i%2)*98, y:int=64+(int(i/2))*24;
            var original:Number=spec[2] ? Number(selected.template[spec[2]](true)) : 1;
            addChild(word(spec[1],x,y+2,43,20,11,0xe8f6f3));
            var field:TextField=input(String(Math.round(original*1000)/1000),x+42,y,51,21);
            field.name="promeItem_"+spec[0];
            field.restrict=spec[3] ? "0-9\\-" : "0-9.\\-";
            field.maxChars=11;
            addChild(field);
            fields[spec[0]]={field:field,whole:spec[3]};
         }
         button(this,"模板重置",0,212,80,26,function():void { draw(); });
         button(this,"加入背包",88,212,104,26,submit,true);
      }

      private function submit() : void
      {
         var values:Object={};
         for (var key:String in fields)
         {
            var raw:String=fields[key].field.text;
            var n:Number=Number(raw);
            if(!raw || !isFinite(n) || (fields[key].whole && (n!=Math.floor(n) || n<-2147483648 || n>2147483647)) ||
               (key=="num" && (n<1 || n>9999)))
            {
               report("请检查数值，数量为 1–9999");
               return;
            }
            values[key]=n;
         }
         try { report(actions.addItem(selected,values)); }
         catch(error:Error) { report(error.message); }
      }

      private function input(value:String,x:int,y:int,w:int,h:int) : TextField
      {
         var field:TextField=new TextField();
         field.type=TextFieldType.INPUT;
         field.defaultTextFormat=new TextFormat("Microsoft YaHei",12,0xf0f8f4);
         field.border=true; field.borderColor=0x759b94;
         field.background=true; field.backgroundColor=0x172d34;
         field.x=x;field.y=y;field.width=w;field.height=h;field.text=value;
         field.addEventListener(KeyboardEvent.KEY_DOWN,stopKey);
         field.addEventListener(KeyboardEvent.KEY_UP,stopKey);
         return field;
      }

      private function stopKey(e:KeyboardEvent) : void { e.stopPropagation(); }
   }
}
