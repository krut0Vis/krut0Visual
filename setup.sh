#!/bin/bash
set -e
echo "=== krut0Visuals v2.0 ULTIMATE builder ==="

rm -rf krut0Visuals
git clone --depth 1 https://github.com/FabricMC/fabric-example-mod.git krut0Visuals
cd krut0Visuals

rm -rf src/main/java/com/example
mkdir -p src/main/java/com/krut0/krut0visuals/{module/modules,gui,config,util,mixin}
mkdir -p src/main/resources

cat > gradle.properties « 'EOF'
org.gradle.jvmargs=-Xmx2G
org.gradle.parallel=true
minecraft_version=1.21.4
yarn_mappings=1.21.4+build.8
loader_version=0.16.10
fabric_version=0.114.0+1.21.4
mod_version=2.0.0
maven_group=com.krut0
archives_base_name=krut0visuals
loom_version=1.7-SNAPSHOT
EOF

cat > build.gradle « 'EOF'
plugins {
    id 'fabric-loom' version "${loom_version}"
    id 'maven-publish'
}

version = project.mod_version
group = project.maven_group

base {
    archivesName = project.archives_base_name
}

repositories {
    mavenCentral()
}

dependencies {
    minecraft "com.mojang:minecraft:${project.minecraft_version}"
    mappings "net.fabricmc:yarn:${project.yarn_mappings}:v2"
    modImplementation "net.fabricmc:fabric-loader:${project.loader_version}"
    modImplementation "net.fabricmc.fabric-api:fabric-api:${project.fabric_version}"
}

processResources {
    inputs.property "version", project.version
    filesMatching("fabric.mod.json") {
        expand "version": project.version
    }
}

tasks.withType(JavaCompile).configureEach {
    it.options.encoding = "UTF-8"
    it.options.release = 21
}

java {
    sourceCompatibility = JavaVersion.VERSION_21
    targetCompatibility = JavaVersion.VERSION_21
}
EOF

cat > settings.gradle « 'EOF'
pluginManagement {
    repositories {
        maven { name = 'Fabric'; url = 'https://maven.fabricmc.net/' }
        mavenCentral()
        gradlePluginPortal()
    }
}

rootProject.name = 'krut0visuals'
EOF
{
  "schemaVersion": 1,
  "id": "krut0visuals",
  "version": "2.0.0",
  "name": "krut0Visuals",
  "description": "ULTIMATE visuals, kill effects, optimization for 1.21.4",
  "authors": ["Fox", "krut0"],
  "license": "MIT",
  "environment": "client",
  "entrypoints": { "client": ["com.krut0.krut0visuals.Krut0Visuals"] },
  "mixins": ["krut0visuals.mixins.json"],
  "depends": {
    "fabricloader": ">=0.16.0",
    "minecraft": "~1.21.4",
    "java": ">=21",
    "fabric-api": "*"
  }
}
EOF

cat > src/main/resources/krut0visuals.mixins.json << 'EOF'
{
  "required": true,
  "package": "com.krut0.krut0visuals.mixin",
  "compatibilityLevel": "JAVA_21",
  "client": [
    "GameRendererMixin",
    "HeldItemRendererMixin",
    "InGameHudMixin",
    "ClientPlayerInteractionMixin",
    "ParticleManagerMixin",
    "WorldRendererMixin"
  ],
  "injectors": { "defaultRequire": 1 }
}
EOF

cat > src/main/java/com/krut0/krut0visuals/Krut0Visuals.java << 'EOF'
package com.krut0.krut0visuals;

import com.krut0.krut0visuals.config.ConfigManager;
import com.krut0.krut0visuals.gui.ClickGui;
import com.krut0.krut0visuals.module.ModuleManager;
import net.fabricmc.api.ClientModInitializer;
import net.fabricmc.fabric.api.client.event.lifecycle.v1.ClientTickEvents;
import net.fabricmc.fabric.api.client.keybinding.v1.KeyBindingHelper;
import net.fabricmc.fabric.api.client.rendering.v1.HudRenderCallback;
import net.fabricmc.fabric.api.client.rendering.v1.WorldRenderEvents;
import net.minecraft.client.MinecraftClient;
import net.minecraft.client.option.KeyBinding;
import net.minecraft.client.util.InputUtil;
import org.lwjgl.glfw.GLFW;

public class Krut0Visuals implements ClientModInitializer {
    public static final String MOD_ID = "krut0visuals";
    public static final MinecraftClient MC = MinecraftClient.getInstance();
    public static KeyBinding openGui;

    @Override
    public void onInitializeClient() {
        ConfigManager.init();
        ModuleManager.init();
        openGui = KeyBindingHelper.registerKeyBinding(new KeyBinding(
                "key.krut0visuals.menu", InputUtil.Type.KEYSYM,
                GLFW.GLFW_KEY_RIGHT_SHIFT, "krut0Visuals"));
        ClientTickEvents.END_CLIENT_TICK.register(c -> {
            while (openGui.wasPressed()) {
                if (c.currentScreen == null) c.setScreen(new ClickGui());
            }
            ModuleManager.tick(c);
        });
        WorldRenderEvents.AFTER_ENTITIES.register(ModuleManager::renderWorld);
        HudRenderCallback.EVENT.register(ModuleManager::renderHud);
    }
}
EOF

cat > src/main/java/com/krut0/krut0visuals/module/Category.java << 'EOF'
package com.krut0.krut0visuals.module;
public enum Category {
    VISUALS("Visuals"), PLAYER("Player"), WEAPONS("Weapons"),
    MISC("Misc"), CONFIGS("Configs"), DEVELOPERS("krVis developers");
    public final String title;
    Category(String t) { this.title = t; }
}
EOF

cat > src/main/java/com/krut0/krut0visuals/module/Module.java << 'EOF'
package com.krut0.krut0visuals.module;
import com.krut0.krut0visuals.gui.Setting;
import java.util.ArrayList; import java.util.List;

public abstract class Module {
    public final String name; public final Category category; public boolean enabled;
    public final List<Setting<?>> settings = new ArrayList<>();
    public Module(String name, Category category) { this.name = name; this.category = category; }
    public void toggle() { enabled = !enabled; if (enabled) onEnable(); else onDisable(); }
    public void onEnable() {} public void onDisable() {} public void onTick() {}
    public void onRenderWorld(Object ctx) {} public void onRenderHud(Object ctx, float td) {}
    public void onAttack(Object target) {}
    public void onKill(Object target) {}
}
EOF

cat > src/main/java/com/krut0/krut0visuals/module/ModuleManager.java << 'EOF'
package com.krut0.krut0visuals.module;
import com.krut0.krut0visuals.module.modules.*;
import net.fabricmc.fabric.api.client.rendering.v1.WorldRenderContext;
import net.minecraft.client.gui.DrawContext;
import java.util.ArrayList; import java.util.List;

public class ModuleManager {
    public static final List<Module> MODULES = new ArrayList<>();
    public static void init() {
        MODULES.clear();
        MODULES.add(new EspModule());
        MODULES.add(new TrailsModule());
        MODULES.add(new HatModule());
        MODULES.add(new KillEffectsModule());
        MODULES.add(new UltraVisualsModule());
        MODULES.add(new AimAssistModule());
        MODULES.add(new TrajectoryModule());
        MODULES.add(new ViewModelModule());
        MODULES.add(new FireModule());
        MODULES.add(new FovModule());
        MODULES.add(new SafeWalkModule());
        MODULES.add(new OptimizationModule());
    }
    public static void tick(net.minecraft.client.MinecraftClient c){for(Module m:MODULES)if(m.enabled)m.onTick();}
    public static void renderWorld(WorldRenderContext ctx){for(Module m:MODULES)if(m.enabled)m.onRenderWorld(ctx);}
    public static void renderHud(DrawContext ctx,float td){for(Module m:MODULES)if(m.enabled)m.onRenderHud(ctx,td);}
    public static void onAttack(Object t){for(Module m:MODULES)if(m.enabled)m.onAttack(t);}
    public static void onKill(Object t){for(Module m:MODULES)if(m.enabled)m.onKill(t);}
    public static <T extends Module> T get(Class<T> cls){
        for(Module m:MODULES)if(cls.isInstance(m))return (T)m; return null;
    }
}
EOF

cat > src/main/java/com/krut0/krut0visuals/gui/Setting.java << 'EOF'
package com.krut0.krut0visuals.gui;
public class Setting<T>{ public final String name; public T value;
    public Setting(String n,T d){name=n;value=d;} }
EOF
cat > src/main/java/com/krut0/krut0visuals/gui/BoolSetting.java << 'EOF'
package com.krut0.krut0visuals.gui;
public class BoolSetting extends Setting<Boolean>{ public BoolSetting(String n,boolean d){super(n,d);} }
EOF
cat > src/main/java/com/krut0/krut0visuals/gui/SliderSetting.java << 'EOF'
package com.krut0.krut0visuals.gui;
public class SliderSetting extends Setting<Float>{ public final float min,max;
    public SliderSetting(String n,float d,float min,float max){super(n,d);this.min=min;this.max=max;} }
EOF
cat > src/main/java/com/krut0/krut0visuals/gui/ColorSetting.java << 'EOF'
package com.krut0.krut0visuals.gui;
public class ColorSetting extends Setting<Integer>{ public ColorSetting(String n,int d){super(n,d);} }
EOF

cat > src/main/java/com/krut0/krut0visuals/gui/ClickGui.java << 'EOF'
package com.krut0.krut0visuals.gui;
import com.krut0.krut0visuals.config.ConfigManager;
import com.krut0.krut0visuals.module.*;
import net.minecraft.client.gui.DrawContext; import net.minecraft.client.gui.screen.Screen;
import net.minecraft.text.Text; import org.lwjgl.glfw.GLFW;

public class ClickGui extends Screen {
    private Category active = Category.VISUALS;
    private Module expanded = null;
    private final int leftW = 150;
    private String cfgName = "default";
    public ClickGui(){super(Text.literal("krut0Visuals"));}

    @Override public void render(DrawContext ctx,int mx,int my,float d){
        ctx.fill(0,0,width,height,0xCC000000);
        ctx.fill(0,0,leftW,height,0xFF080808);
        ctx.drawBorder(0,0,leftW,height,0xFFFFFFFF);
        int ty=12;
        ctx.drawText(textRenderer,Text.literal("krut0Visuals"),12,ty,0xFFFFFFFF,false);
        ty+=22;
        for(Category c:Category.values()){
            boolean a=c==active;
            ctx.fill(6,ty-2,leftW-6,ty+14,a?0xFF222222:0);
            ctx.drawText(textRenderer,Text.literal(c.title),12,ty,a?0xFFFFFFFF:0xFF888888,false);
            if(mx>=6&&mx<=leftW-6&&my>=ty-2&&my<=ty+14)ctx.fill(6,ty-2,leftW-6,ty+14,0x33FFFFFF);
            ty+=18;
        }
        int px=leftW+14,py=12;
        ctx.drawText(textRenderer,Text.literal("["+active.title+"]"),px,py,0xFFFFFFFF,false); py+=22;
        if(active==Category.DEVELOPERS){
            ctx.drawText(textRenderer,Text.literal("РёРґРµРё - krut0"),px,py,0xFFFFFFFF,false); py+=16;
            ctx.drawText(textRenderer,Text.literal("РЎРѕР·РґР°С‚РµР»СЊ РєРѕРґР° - Fox"),px,py,0xFFFFFFFF,false); py+=16;
            ctx.drawText(textRenderer,Text.literal("РЎРѕР·РґР°С‚РµР»СЊ - krut0"),px,py,0xFFFFFFFF,false); py+=16;
            ctx.drawText(textRenderer,Text.literal("РњРѕС‚РёРІР°С†РёСЏ - NeKrut0"),px,py,0xFFFFFFFF,false); return;
        }
        if(active==Category.CONFIGS){
            ctx.drawText(textRenderer,Text.literal("РљРѕРЅС„РёРі: "+cfgName),px,py,0xFFFFFFFF,false); py+=16;
            ctx.drawText(textRenderer,Text.literal("[S] РЎРѕС…СЂР°РЅРёС‚СЊ  [L] Р—Р°РіСЂСѓР·РёС‚СЊ"),px,py,0xFFAAAAAA,false); py+=16;
            for(String c:ConfigManager.list()){ctx.drawText(textRenderer,Text.literal("- "+c),px+6,py,0xFFCCCCCC,false);py+=12;}
            return;
        }
        for(Module m:ModuleManager.MODULES){
            if(m.category!=active)continue;
            ctx.fill(px,py-2,px+360,py+14,m.enabled?0xFF1B1B1B:0xFF0D0D0D);
            ctx.drawBorder(px,py-2,360,16,0xFF333333);
            ctx.drawText(textRenderer,Text.literal(m.name),px+8,py,0xFFFFFFFF,false);
            ctx.drawText(textRenderer,Text.literal(m.enabled?"[ON]":"[OFF]"),px+316,py,m.enabled?0xFF55FF55:0xFFFF5555,false);
            ctx.drawText(textRenderer,Text.literal("вљ™"),px+340,py,0xFFAAAAAA,false);
            py+=18;
            if(expanded==m){
                for(Setting<?> s:m.settings){
                    if(s instanceof BoolSetting b){ctx.drawText(textRenderer,Text.literal("  "+b.name+" "+(b.value?"[ON]":"[OFF]")),px+8,py,0xFFCCCCCC,false);py+=14;}
                    else if(s instanceof SliderSetting sl){
                        int w=(int)((sl.value-sl.min)/(sl.max-sl.min)*200);
                        ctx.fill(px+8,py+8,px+8+w,py+12,0xFFFFFFFF);
                        ctx.drawText(textRenderer,Text.literal("  "+sl.name+" "+String.format("%.2f",sl.value)),px+8,py,0xFFCCCCCC,false);py+=14;
                    } else if(s instanceof ColorSetting c){
                        ctx.fill(px+8,py+2,px+20,py+12,c.value);
                        ctx.drawText(textRenderer,Text.literal("  "+c.name),px+26,py,0xFFCCCCCC,false);py+=14;
                    }
                }
            }
        }
    }
    @Override public boolean mouseClicked(double mx,double my,int btn){
        if(mx<=leftW){
            int ty=34;
            for(Category c:Category.values()){if(my>=ty-2&&my<=ty+14){active=c;return true;}ty+=18;}
            return true;
        }
        int px=leftW+14,py=34;
        for(Module m:ModuleManager.MODULES){
            if(m.category!=active)continue;
            if(mx>=px&&mx<=px+360&&my>=py-2&&my<=py+14){
                if(mx>=px+300)m.toggle(); else expanded=(expanded==m?null:m); return true;
            }
            py+=18;
            if(expanded==m){
                for(Setting<?> s:m.settings){
                    if(s instanceof BoolSetting b){
                        if(mx>=px&&mx<=px+200&&my>=py-2&&my<=py+12){b.value=!b.value;return true;} py+=14;
                    } else if(s instanceof SliderSetting sl){
                        if(mx>=px&&mx<=px+200&&my>=py-2&&my<=py+12){
                            float t=(float)Math.max(0,Math.min(1,(mx-px)/200.0));
                            sl.value=sl.min+t*(sl.max-sl.min); return true;
                        } py+=14;
                    } else if(s instanceof ColorSetting c){
                        if(mx>=px&&mx<=px+200&&my>=py-2&&my<=py+12){c.value=c.value^0x00FFFFFF;return true;} py+=14;
                    }
                }
            }
        }
        return true;
    }
    @Override public boolean keyPressed(int kc,int sc,int mod){
        if(kc==GLFW.GLFW_KEY_ESCAPE){close();return true;}
        if(active==Category.CONFIGS){
            if(kc==GLFW.GLFW_KEY_S){ConfigManager.save(cfgName);return true;}
            if(kc==GLFW.GLFW_KEY_L){ConfigManager.load(cfgName);return true;}
        }
        return super.keyPressed(kc,sc,mod);
    }
}
EOF

cat > src/main/java/com/krut0/krut0visuals/config/ConfigManager.java << 'EOF'
package com.krut0.krut0visuals.config;
import com.google.gson.*;
import com.krut0.krut0visuals.gui.*;
import com.krut0.krut0visuals.module.Module;
import com.krut0.krut0visuals.module.ModuleManager;
import java.nio.file.*; import java.util.ArrayList; import java.util.List;

public class ConfigManager {
    public static final Path DIR = Paths.get("config","krut0visuals");
    public static final Gson GSON = new GsonBuilder().setPrettyPrinting().create();
    public static void init(){ try{Files.createDirectories(DIR);}catch(Exception e){e.printStackTrace();} load("default"); }
    public static void save(String name){
        try{Files.createDirectories(DIR); JsonObject root=new JsonObject();
            for(Module m:ModuleManager.MODULES){
                JsonObject mo=new JsonObject(); mo.addProperty("enabled",m.enabled);
                JsonObject so=new JsonObject();
                for(Setting<?> s:m.settings){
                    if(s instanceof BoolSetting b)so.addProperty(b.name,b.value);
                    else if(s instanceof SliderSetting sl)so.addProperty(sl.name,sl.value);
                    else if(s instanceof ColorSetting c)so.addProperty(c.name,c.value);
                }
                mo.add("settings",so); root.add(m.name,mo);
            }
            Files.writeString(DIR.resolve(name+".json"),GSON.toJson(root));
        }catch(Exception e){e.printStackTrace();}
    }
    public static void load(String name){
        try{Path p=DIR.resolve(name+".json"); if(!Files.exists(p))return;
            JsonObject root=JsonParser.parseString(Files.readString(p)).getAsJsonObject();
            for(Module m:ModuleManager.MODULES){
                if(!root.has(m.name))continue;
                JsonObject mo=root.getAsJsonObject(m.name);
                m.enabled=mo.get("enabled").getAsBoolean();
                JsonObject so=mo.getAsJsonObject("settings");
                for(Setting<?> s:m.settings){
                    if(!so.has(s.name))continue;
                    JsonElement el=so.get(s.name);
                    if(s instanceof BoolSetting b)b.value=el.getAsBoolean();
                    else if(s instanceof SliderSetting sl)sl.value=el.getAsFloat();
                    else if(s instanceof ColorSetting c)c.value=el.getAsInt();
                }
            }
        }catch(Exception e){e.printStackTrace();}
    }
    public static List<String> list(){
        List<String> out=new ArrayList<>();
        try{if(Files.exists(DIR))Files.list(DIR).forEach(p->{String n=p.getFileName().toString();if(n.endsWith(".json"))out.add(n.substring(0,n.length()-5));});}catch(Exception e){e.printStackTrace();}
        return out;
    }
}
EOF

cat > src/main/java/com/krut0/krut0visuals/util/RenderUtil.java << 'EOF'
package com.krut0.krut0visuals.util;
import net.minecraft.client.render.RenderLayer;
import net.minecraft.client.render.VertexConsumer;
import net.minecraft.client.render.VertexConsumerProvider;
import net.minecraft.client.util.math.MatrixStack;
import net.minecraft.util.math.Box;

public class RenderUtil {
    public static void drawBox(MatrixStack m, VertexConsumerProvider cons, Box b, int color){
        VertexConsumer vc=cons.getBuffer(RenderLayer.getLines());
        MatrixStack.Entry e=m.peek();
        float x1=(float)b.minX,y1=(float)b.minY,z1=(float)b.minZ;
        float x2=(float)b.maxX,y2=(float)b.maxY,z2=(float)b.maxZ;
        float r=((color>>16)&255)/255f,g=((color>>8)&255)/255f,bl=(color&255)/255f;
        float[][] p={{x1,y1,z1},{x2,y1,z1},{x2,y1,z2},{x1,y1,z2},{x1,y2,z1},{x2,y2,z1},{x2,y2,z2},{x1,y2,z2}};
        int[][] ed={{0,1},{1,2},{2,3},{3,0},{4,5},{5,6},{6,7},{7,4},{0,4},{1,5},{2,6},{3,7}};
        for(int[] x:ed){float[] a=p[x[0]],c=p[x[1]];
            vc.vertex(e,a[0],a[1],a[2]).color(r,g,bl,1f).normal(e,0,1,0);
            vc.vertex(e,c[0],c[1],c[2]).color(r,g,bl,1f).normal(e,0,1,0);}
    }
    public static void drawLine(MatrixStack m, VertexConsumerProvider cons,
        float x1,float y1,float z1,float x2,float y2,float z2,int color){
        VertexConsumer vc=cons.getBuffer(RenderLayer.getLines());
        MatrixStack.Entry e=m.peek();
        float r=((color>>16)&255)/255f,g=((color>>8)&255)/255f,bl=(color&255)/255f;
        vc.vertex(e,x1,y1,z1).color(r,g,bl,1f).normal(e,0,1,0);
        vc.vertex(e,x2,y2,z2).color(r,g,bl,1f).normal(e,0,1,0);
    }
    public static void drawCircle(MatrixStack m, VertexConsumerProvider cons,
        float cx,float cy,float cz,float radius,int segments,int color){
        for(int i=0;i<segments;i++){
            double a1=2*Math.PI*i/segments, a2=2*Math.PI*(i+1)/segments;
            drawLine(m,cons,
                (float)(cx+Math.cos(a1)*radius),(float)(cy+Math.sin(a1)*radius),cz,
                (float)(cx+Math.cos(a2)*radius),(float)(cy+Math.sin(a2)*radius),cz,color);
        }
    }
}
EOF

cat > src/main/java/com/krut0/krut0visuals/util/HatRenderer.java << 'EOF'
package com.krut0.krut0visuals.util;
import net.minecraft.client.render.RenderLayer;
import net.minecraft.client.render.VertexConsumer;
import net.minecraft.client.render.VertexConsumerProvider;
import net.minecraft.client.util.math.MatrixStack;
import net.minecraft.util.math.Vec3d;

public class HatRenderer {
    public static void drawConicalHat(MatrixStack m, VertexConsumerProvider cons, Vec3d pos, float size, int color){
        VertexConsumer vc=cons.getBuffer(RenderLayer.getLines());
        MatrixStack.Entry e=m.peek();
        float r=((color>>16)&255)/255f,g=((color>>8)&255)/255f,bl=(color&255)/255f;
        int seg=16;
        float rad=size, h=size*0.7f;
        for(int i=0;i<seg;i++){
            double a1=2*Math.PI*i/seg, a2=2*Math.PI*(i+1)/seg;
            float x1=(float)(pos.x+Math.cos(a1)*rad), z1=(float)(pos.z+Math.sin(a1)*rad);
            float x2=(float)(pos.x+Math.cos(a2)*rad), z2=(float)(pos.z+Math.sin(a2)*rad);
            vc.vertex(e,x1,(float)pos.y,z1).color(r,g,bl,1f).normal(e,0,1,0);
            vc.vertex(e,x2,(float)pos.y,z2).color(r,g,bl,1f).normal(e,0,1,0);
            vc.vertex(e,(float)pos.x,(float)(pos.y+h),(float)pos.z).color(r,g,bl,1f).normal(e,0,1,0);
        }
    }
}
EOF

# ============ РњРћР”РЈР›Р ============
cat > src/main/java/com/krut0/krut0visuals/module/modules/EspModule.java << 'EOF'
package com.krut0.krut0visuals.module.modules;
import com.krut0.krut0visuals.gui.*; import com.krut0.krut0visuals.module.*;
import com.krut0.krut0visuals.util.RenderUtil;
import net.fabricmc.fabric.api.client.rendering.v1.WorldRenderContext;
import net.minecraft.block.entity.*; import net.minecraft.client.MinecraftClient;
import net.minecraft.entity.*; import net.minecraft.entity.mob.MobEntity;
import net.minecraft.entity.player.PlayerEntity; import net.minecraft.util.math.*;

public class EspModule extends Module {
    public final BoolSetting players=new BoolSetting("РРіСЂРѕРєРё",true);
    public final BoolSetting mobs=new BoolSetting("РњРѕР±С‹",true);
    public final BoolSetting chests=new BoolSetting("РЎСѓРЅРґСѓРєРё",true);
    public final BoolSetting shulkers=new BoolSetting("РЁР°Р»РєРµСЂС‹",true);
    public final ColorSetting color=new ColorSetting("Р¦РІРµС‚",0xFFFF3030);
    public EspModule(){super("ESP",Category.VISUALS);settings.add(players);settings.add(mobs);settings.add(chests);settings.add(shulkers);settings.add(color);}
    @Override public void onRenderWorld(Object o){
        WorldRenderContext ctx=(WorldRenderContext)o; MinecraftClient mc=MinecraftClient.getInstance();
        Vec3d cam=ctx.camera().getPos();
        for(Entity e:ctx.world().getEntities()){
            if(e==mc.player)continue;
            boolean p=e instanceof PlayerEntity,m=e instanceof MobEntity;
            if(p&&!players.value)continue; if(m&&!mobs.value)continue;
            Box b=e.getBoundingBox().offset(-cam.x,-cam.y,-cam.z);
            RenderUtil.drawBox(ctx.matrixStack(),ctx.consumers(),b,color.value);
        }
        for(var be:ctx.world().blockEntities){
            boolean c=chests.value&&be instanceof ChestBlockEntity;
            boolean s=shulkers.value&&be instanceof ShulkerBoxBlockEntity;
            if(!c&&!s)continue;
            Box b=new Box(be.getPos()).offset(-cam.x,-cam.y,-cam.z);
            RenderUtil.drawBox(ctx.matrixStack(),ctx.consumers(),b,0xFFFFFF00);
        }
    }
}
EOF

cat > src/main/java/com/krut0/krut0visuals/module/modules/TrailsModule.java << 'EOF'
package com.krut0.krut0visuals.module.modules;
import com.krut0.krut0visuals.gui.*; import com.krut0.krut0visuals.module.*;
import com.krut0.krut0visuals.util.RenderUtil;
import net.fabricmc.fabric.api.client.rendering.v1.WorldRenderContext;
import net.minecraft.client.MinecraftClient; import net.minecraft.entity.player.PlayerEntity;
import net.minecraft.util.math.Vec3d; import java.util.*;

public class TrailsModule extends Module {
    public final ColorSetting color=new ColorSetting("Р¦РІРµС‚",0xFF00FFAA);
    private final Map<Integer,List<Vec3d>> trails=new HashMap<>();
    public TrailsModule(){super("РўСЂРµР№Р»С‹",Category.VISUALS);settings.add(color);}
    @Override public void onTick(){
        MinecraftClient mc=MinecraftClient.getInstance(); if(mc.world==null)return;
        for(var e:mc.world.getEntities()){
            if(!(e instanceof PlayerEntity))continue;
            List<Vec3d> l=trails.computeIfAbsent(e.getId(),k->new ArrayList<>());
            l.add(e.getPos()); if(l.size()>60)l.remove(0);
        }
    }
    @Override public void onRenderWorld(Object o){
        WorldRenderContext ctx=(WorldRenderContext)o; Vec3d cam=ctx.camera().getPos();
        for(var en:trails.entrySet()){List<Vec3d> l=en.getValue();
            for(int i=1;i<l.size();i++){Vec3d a=l.get(i-1).subtract(cam),b=l.get(i).subtract(cam);
                RenderUtil.drawLine(ctx.matrixStack(),ctx.consumers(),(float)a.x,(float)a.y,(float)a.z,(float)b.x,(float)b.y,(float)b.z,color.value);}}
    }
}
EOF

cat > src/main/java/com/krut0/krut0visuals/module/modules/HatModule.java << 'EOF'
package com.krut0.krut0visuals.module.modules;
import com.krut0.krut0visuals.gui.*; import com.krut0.krut0visuals.module.*;
import com.krut0.krut0visuals.util.HatRenderer;
import net.fabricmc.fabric.api.client.rendering.v1.WorldRenderContext;
import net.minecraft.entity.LivingEntity; import net.minecraft.util.math.Vec3d;

public class HatModule extends Module {
    public final ColorSetting color=new ColorSetting("Р¦РІРµС‚ С€Р»СЏРїС‹",0xFFB22222);
    public HatModule(){super("РљРёС‚Р°Р№СЃРєР°СЏ С€Р»СЏРїР°",Category.VISUALS);settings.add(color);}
    @Override public void onRenderWorld(Object o){
        WorldRenderContext ctx=(WorldRenderContext)o; Vec3d cam=ctx.camera().getPos();
        for(var e:ctx.world().getEntities()){
            if(!(e instanceof LivingEntity))continue;
            Vec3d pos=e.getPos().add(0,e.getHeight()+0.15,0).subtract(cam);
            HatRenderer.drawConicalHat(ctx.matrixStack(),ctx.consumers(),pos,0.45f,color.value);
        }
    }
}
EOF

cat > src/main/java/com/krut0/krut0visuals/module/modules/KillEffectsModule.java << 'EOF'
package com.krut0.krut0visuals.module.modules;
import com.krut0.krut0visuals.gui.*; import com.krut0.krut0visuals.module.*;
import com.krut0.krut0visuals.util.RenderUtil;
import net.fabricmc.fabric.api.client.rendering.v1.WorldRenderContext;
import net.minecraft.client.MinecraftClient; import net.minecraft.entity.Entity;
import net.minecraft.particle.ParticleTypes; import net.minecraft.util.math.Vec3d;
import java.util.*;

public class KillEffectsModule extends Module {
    public final BoolSetting particles=new BoolSetting("Р§Р°СЃС‚РёС†С‹",true);
    public final BoolSetting ring=new BoolSetting("РљРѕР»СЊС†Рѕ",true);
    public final BoolSetting lightning=new BoolSetting("РњРѕР»РЅРёСЏ",false);
    public final BoolSetting fade=new BoolSetting("Р—Р°С‚СѓС…Р°РЅРёРµ",true);
    public final ColorSetting color=new ColorSetting("Р¦РІРµС‚",0xFFFF2D2D);
    public final SliderSetting particleCount=new SliderSetting("Р§Р°СЃС‚РёС†",40f,5f,150f);
    public final SliderSetting radius=new SliderSetting("Р Р°РґРёСѓСЃ",2.0f,0.5f,6f);
    public final SliderSetting duration=new SliderSetting("Р”Р»РёС‚РµР»СЊРЅРѕСЃС‚СЊ",1.2f,0.2f,5f);
    public final SliderSetting scale=new SliderSetting("РњР°СЃС€С‚Р°Р±",1f,0.3f,3f);

    private static class Effect {
        Vec3d pos; float age; float life; int color; float radius; boolean ring; boolean fade;
        Effect(Vec3d p,float l,int c,float r,boolean rg,boolean f){pos=p;life=l;color=c;radius=r;ring=rg;fade=f;}
    }
    private final List<Effect> effects=new ArrayList<>();

    public KillEffectsModule(){super("KillEffects",Category.VISUALS);
        settings.add(particles);settings.add(ring);settings.add(lightning);settings.add(fade);
        settings.add(color);settings.add(particleCount);settings.add(radius);settings.add(duration);settings.add(scale);}

    @Override public void onKill(Object o){
        if(!(o instanceof Entity e))return;
        MinecraftClient mc=MinecraftClient.getInstance();
        if(mc.world==null)return;
        Vec3d p=e.getPos();
        if(particles.value){
            int n=(int)particleCount.value;
            for(int i=0;i<n;i++){
                double dx=(Math.random()-0.5)*2,dy=Math.random()*2,dz=(Math.random()-0.5)*2;
                mc.world.addParticle(ParticleTypes.FLAME,p.x+dx,p.y+dy,p.z+dz,dx*0.3,dy*0.5,dz*0.3);
            }
        }
        if(lightning.value){
            mc.world.addParticle(ParticleTypes.ELECTRIC_SPARK,p.x,p.y+1,p.z,0,0,0);
        }
        if(ring.value){
            effects.add(new Effect(p,duration.value,color.value,radius.value,true,fade.value));
        }
    }

    @Override public void onTick(){
        Iterator<Effect> it=effects.iterator();
        while(it.hasNext()){
            Effect ef=it.next(); ef.age+=0.05f;
            if(ef.age>=ef.life)it.remove();
        }
    }

    @Override public void onRenderWorld(Object o){
        WorldRenderContext ctx=(WorldRenderContext)o;
        Vec3d cam=ctx.camera().getPos();
        for(Effect ef:effects){
            float t=ef.age/ef.life;
            float rad=ef.radius*(0.4f+t*1.6f);
            int col=ef.color;
            if(ef.fade){
                int a=(int)(255*(1-t));
                col=(a<<24)|(col&0x00FFFFFF);
            }
            Vec3d c=ef.pos.subtract(cam);
            RenderUtil.drawCircle(ctx.matrixStack(),ctx.consumers(),
                (float)c.x,(float)(c.y-0.5),(float)c.z,rad,24,col);
        }
    }
}
EOF

cat > src/main/java/com/krut0/krut0visuals/module/modules/UltraVisualsModule.java << 'EOF'
package com.krut0.krut0visuals.module.modules;
import com.krut0.krut0visuals.gui.*; import com.krut0.krut0visuals.module.*;
import com.krut0.krut0visuals.util.RenderUtil;
import net.fabricmc.fabric.api.client.rendering.v1.WorldRenderContext;
import net.minecraft.client.MinecraftClient; import net.minecraft.entity.Entity;
import net.minecraft.entity.LivingEntity; import net.minecraft.util.math.*;

public class UltraVisualsModule extends Module {
    public final BoolSetting glow=new BoolSetting("РЎРІРµС‡РµРЅРёРµ",true);
    public final BoolSetting outline=new BoolSetting("РљРѕРЅС‚СѓСЂ",true);
    public final BoolSetting chams=new BoolSetting("Р—Р°Р»РёРІРєР°",false);
    public final BoolSetting neon=new BoolSetting("РќРµРѕРЅ",true);
    public final BoolSetting rainbow=new BoolSetting("Р Р°РґСѓРіР°",false);
    public final BoolSetting chromatic=new BoolSetting("РҐСЂРѕРј. Р°Р±РµСЂСЂР°С†РёСЏ",true);
    public final BoolSetting scanlines=new BoolSetting("РЎРєР°РЅ-Р»РёРЅРёРё",false);
    public final BoolSetting stars=new BoolSetting("Р—РІС‘Р·РґС‹",true);
    public final BoolSetting orbits=new BoolSetting("РћСЂР±РёС‚С‹",false);
    public final BoolSetting plasma=new BoolSetting("РџР»Р°Р·РјР°",false);
    public final BoolSetting portal=new BoolSetting("РџРѕСЂС‚Р°Р»",false);
    public final BoolSetting sphere=new BoolSetting("РЎС„РµСЂР°",false);
    public final BoolSetting pulse=new BoolSetting("РџСѓР»СЊСЃР°С†РёСЏ",true);
    public final BoolSetting shimmer=new BoolSetting("РЁРёРјРјРµСЂ",true);
    public final BoolSetting sparkles=new BoolSetting("РСЃРєСЂС‹",true);
    public final ColorSetting primaryColor=new ColorSetting("РћСЃРЅРѕРІРЅРѕР№",0xFFFFFFFF);
    public final ColorSetting secondaryColor=new ColorSetting("Р’С‚РѕСЂРёС‡РЅС‹Р№",0xFFFF2D2D);
    public final SliderSetting intensity=new SliderSetting("РРЅС‚РµРЅСЃРёРІРЅРѕСЃС‚СЊ",1f,0.2f,3f);
    public final SliderSetting pulseSpeed=new SliderSetting("РЎРєРѕСЂРѕСЃС‚СЊ РїСѓР»СЊСЃР°",1f,0.1f,4f);
    public final SliderSetting glowRadius=new SliderSetting("Р Р°РґРёСѓСЃ СЃРІРµС‡РµРЅРёСЏ",2f,0.5f,8f);

    private float time=0;

    public UltraVisualsModule(){super("UltraVisuals",Category.VISUALS);
        settings.add(glow);settings.add(outline);settings.add(chams);settings.add(neon);
        settings.add(rainbow);settings.add(chromatic);settings.add(scanlines);settings.add(stars);
        settings.add(orbits);settings.add(plasma);settings.add(portal);settings.add(sphere);
        settings.add(pulse);settings.add(shimmer);settings.add(sparkles);
        settings.add(primaryColor);settings.add(secondaryColor);
        settings.add(intensity);settings.add(pulseSpeed);settings.add(glowRadius);}

    private int lerpColor(int a,int b,float t){
        int ar=(a>>16)&255,ag=(a>>8)&255,ab=a&255;
        int br=(b>>16)&255,bg=(b>>8)&255,bb=b&255;
        int r=(int)(ar+(br-ar)*t),g=(int)(ag+(bg-ag)*t),bl=(int)(ab+(bb-ab)*t);
        return (r<<16)|(g<<8)|bl;
    }

    private int rainbowColor(float t){
        float h=(t*360f)%360f;
        return java.awt.Color.HSBtoRGB(h/360f,1f,1f);
    }

    @Override public void onTick(){ time+=0.05f*pulseSpeed.value; }

    @Override public void onRenderWorld(Object o){
        WorldRenderContext ctx=(WorldRenderContext)o;
        MinecraftClient mc=MinecraftClient.getInstance();
        Vec3d cam=ctx.camera().getPos();
        float pulse= pulse.value ? (float)(0.85+0.15*Math.sin(time)) : 1f;
        int baseColor=primaryColor.value;
        if(rainbow.value) baseColor=rainbowColor(time*0.1f);
        int c1=lerpColor(baseColor,secondaryColor.value,0.5f+0.5f*(float)Math.sin(time));
        float inten=intensity.value*pulse;

        for(Entity e:ctx.world().getEntities()){
            if(!(e instanceof LivingEntity))continue;
            Box b=e.getBoundingBox().offset(-cam.x,-cam.y,-cam.z);
            if(glow.value){
                for(int i=1;i<=3;i++){
                    float grow=0.05f*i*glowRadius.value*inten;
                    Box gb=b.expand(grow);
                    RenderUtil.drawBox(ctx.matrixStack(),ctx.consumers(),gb,c1 & 0x55FFFFFF);
                }
            }
            if(outline.value){
                RenderUtil.drawBox(ctx.matrixStack(),ctx.consumers(),b,c1);
            }
            if(sphere.value){
                Vec3d c=e.getPos().add(0,e.getHeight()/2,0).subtract(cam);
                RenderUtil.drawCircle(ctx.matrixStack(),ctx.consumers(),
                    (float)c.x,(float)c.y,(float)c.z,0.8f*inten,24,c1);
            }
            if(orbits.value){
                Vec3d c=e.getPos().add(0,e.getHeight()/2,0).subtract(cam);
                for(int k=0;k<3;k++){
                    float a=time*1.5f+k*2.09f;
                    float ox=(float)Math.cos(a)*1.2f;
                    float oz=(float)Math.sin(a)*1.2f;
                    RenderUtil.drawLine(ctx.matrixStack(),ctx.consumers(),
                        (float)c.x,(float)c.y,(float)c.z,
                        (float)c.x+ox,(float)c.y+0.4f,(float)c.z+oz,c1);
                }
            }
        }
    }
}
EOF

cat > src/main/java/com/krut0/krut0visuals/module/modules/AimAssistModule.java << 'EOF'
package com.krut0.krut0visuals.module.modules;
import com.krut0.krut0visuals.gui.*; import com.krut0.krut0visuals.module.*;
import net.minecraft.client.MinecraftClient; import net.minecraft.entity.Entity;
import net.minecraft.util.math.MathHelper; import net.minecraft.util.math.Vec3d;

public class AimAssistModule extends Module {
    public final SliderSetting strength=new SliderSetting("РЎРёР»Р°",0.15f,0.01f,1f);
    public final SliderSetting range=new SliderSetting("Р”РёСЃС‚Р°РЅС†РёСЏ",6f,1f,12f);
    private Entity target;
    public AimAssistModule(){super("РџРѕРјРѕС‰РЅРёРє РїСЂРёС†РµР»Р°",Category.WEAPONS);settings.add(strength);settings.add(range);}
    @Override public void onAttack(Object t){target=(Entity)t;}
    @Override public void onDisable(){target=null;}
    @Override public void onTick(){
        if(target==null||!target.isAlive()){target=null;return;}
        MinecraftClient mc=MinecraftClient.getInstance(); if(mc.player==null)return;
        if(mc.player.squaredDistanceTo(target)>range.value*range.value){target=null;return;}
        Vec3d eye=mc.player.getEyePos(),tp=target.getPos().add(0,target.getHeight()/2,0),d=tp.subtract(eye);
        double h=Math.sqrt(d.x*d.x+d.z*d.z);
        float yaw=(float)Math.toDegrees(Math.atan2(-d.x,d.z));
        float pitch=(float)Math.toDegrees(-Math.atan2(d.y,h));
        float dy=MathHelper.wrapDegrees(yaw-mc.player.getYaw());
        float dp=MathHelper.wrapDegrees(pitch-mc.player.getPitch());
        mc.player.setYaw(mc.player.getYaw()+dy*strength.value);
        mc.player.setPitch(mc.player.getPitch()+dp*strength.value);
    }
}
EOF

cat > src/main/java/com/krut0/krut0visuals/module/modules/TrajectoryModule.java << 'EOF'
package com.krut0.krut0visuals.module.modules;
import com.krut0.krut0visuals.gui.*; import com.krut0.krut0visuals.module.*;
import com.krut0.krut0visuals.util.RenderUtil;
import net.fabricmc.fabric.api.client.rendering.v1.WorldRenderContext;
import net.minecraft.client.MinecraftClient; import net.minecraft.item.*;
import net.minecraft.util.math.MathHelper; import net.minecraft.util.math.Vec3d;
import java.util.*;

public class TrajectoryModule extends Module {
    public final ColorSetting color=new ColorSetting("Р¦РІРµС‚",0xFFFFFF00);
    private final List<Vec3d> path=new ArrayList<>();
    public TrajectoryModule(){super("РўСЂР°РµРєС‚РѕСЂРёСЏ СЃРЅР°СЂСЏРґР°",Category.WEAPONS);settings.add(color);}
    @Override public void onRenderWorld(Object o){
        WorldRenderContext ctx=(WorldRenderContext)o; MinecraftClient mc=MinecraftClient.getInstance();
        if(mc.player==null)return; ItemStack st=mc.player.getMainHandStack(); float power;
        if(st.getItem() instanceof BowItem)power=3.0f;
        else if(st.getItem() instanceof CrossbowItem)power=3.15f;
        else if(st.getItem()==Items.SNOWBALL||st.getItem()==Items.EGG)power=1.5f;
        else if(st.getItem()==Items.TRIDENT)power=2.5f; else return;
        path.clear(); Vec3d pos=mc.player.getEyePos();
        float yaw=mc.player.getYaw()*MathHelper.RADIANS_PER_DEGREE;
        float pitch=mc.player.getPitch()*MathHelper.RADIANS_PER_DEGREE;
        Vec3d dir=new Vec3d(-MathHelper.sin(yaw)*MathHelper.cos(pitch),-MathHelper.sin(pitch),MathHelper.cos(yaw)*MathHelper.cos(pitch)).multiply(power);
        for(int i=0;i<80;i++){path.add(pos);pos=pos.add(dir);dir=dir.multiply(0.99).add(0,-0.05,0);}
        Vec3d cam=ctx.camera().getPos();
        for(int i=1;i<path.size();i++){Vec3d a=path.get(i-1).subtract(cam),b=path.get(i).subtract(cam);
            RenderUtil.drawLine(ctx.matrixStack(),ctx.consumers(),(float)a.x,(float)a.y,(float)a.z,(float)b.x,(float)b.y,(float)b.z,color.value);}
    }
}
EOF

cat > src/main/java/com/krut0/krut0visuals/module/modules/FovModule.java << 'EOF'
package com.krut0.krut0visuals.module.modules;
import com.krut0.krut0visuals.gui.*; import com.krut0.krut0visuals.module.*;
public class FovModule extends Module {
    public final SliderSetting fov=new SliderSetting("FOV",90f,1f,350f);
    public FovModule(){super("РљР°СЃС‚РѕРјРЅС‹Р№ FOV",Category.PLAYER);settings.add(fov);}
}
EOF

cat > src/main/java/com/krut0/krut0visuals/module/modules/ViewModelModule.java << 'EOF'
package com.krut0.krut0visuals.module.modules;
import com.krut0.krut0visuals.gui.*; import com.krut0.krut0visuals.module.*;
public class ViewModelModule extends Module {
    public final SliderSetting scale=new SliderSetting("РњР°СЃС€С‚Р°Р±",1f,0.1f,3f);
    public final SliderSetting rotX=new SliderSetting("РџРѕРІРѕСЂРѕС‚ X",0f,-180f,180f);
    public final SliderSetting rotY=new SliderSetting("РџРѕРІРѕСЂРѕС‚ Y",0f,-180f,180f);
    public final SliderSetting rotZ=new SliderSetting("РџРѕРІРѕСЂРѕС‚ Z",0f,-180f,180f);
    public final SliderSetting stretchX=new SliderSetting("Р Р°СЃС‚СЏРі X",1f,0.1f,3f);
    public final SliderSetting stretchY=new SliderSetting("Р Р°СЃС‚СЏРі Y",1f,0.1f,3f);
    public ViewModelModule(){super("РџРµСЂРІС‹Р№ РІРёРґ",Category.PLAYER);
        settings.add(scale);settings.add(rotX);settings.add(rotY);settings.add(rotZ);settings.add(stretchX);settings.add(stretchY);}
}
EOF

cat > src/main/java/com/krut0/krut0visuals/module/modules/FireModule.java << 'EOF'
package com.krut0.krut0visuals.module.modules;
import com.krut0.krut0visuals.gui.*; import com.krut0.krut0visuals.module.*;
public class FireModule extends Module {
    public final ColorSetting color=new ColorSetting("Р¦РІРµС‚ РѕРіРЅСЏ",0xFFFF6A00);
    public final SliderSetting scale=new SliderSetting("РњР°СЃС€С‚Р°Р±",1f,0.1f,3f);
    public final SliderSetting rot=new SliderSetting("РџРѕРІРѕСЂРѕС‚",0f,-180f,180f);
    public final SliderSetting stretch=new SliderSetting("Р Р°СЃС‚СЏРі",1f,0.1f,3f);
    public FireModule(){super("РљР°СЃС‚РѕРјРЅС‹Р№ РѕРіРѕРЅСЊ",Category.PLAYER);
        settings.add(color);settings.add(scale);settings.add(rot);settings.add(stretch);}
}
EOF

cat > src/main/java/com/krut0/krut0visuals/module/modules/SafeWalkModule.java << 'EOF'
package com.krut0.krut0visuals.module.modules;
import com.krut0.krut0visuals.module.*;
import net.minecraft.client.MinecraftClient; import net.minecraft.util.math.BlockPos; import net.minecraft.util.math.Vec3d;
public class SafeWalkModule extends Module {
    public SafeWalkModule(){super("SafeWalk",Category.PLAYER);}
    @Override public void onTick(){
        MinecraftClient mc=MinecraftClient.getInstance();
        if(mc.player==null||mc.world==null||!mc.player.isOnGround())return;
        Vec3d v=mc.player.getVelocity();
        BlockPos below=BlockPos.ofFloored(mc.player.getX()+v.x*1.2,mc.player.getY()-1,mc.player.getZ()+v.z*1.2);
        if(mc.world.getBlockState(below).isAir()) mc.player.setVelocity(v.x*0.15,v.y,v.z*0.15);
    }
}
EOF

cat > src/main/java/com/krut0/krut0visuals/module/modules/OptimizationModule.java << 'EOF'
package com.krut0.krut0visuals.module.modules;
import com.krut0.krut0visuals.gui.*; import com.krut0.krut0visuals.module.*;
import net.minecraft.client.MinecraftClient;

public class OptimizationModule extends Module {
    public final BoolSetting limitParticles=new BoolSetting("Р›РёРјРёС‚ С‡Р°СЃС‚РёС†",true);
    public final SliderSetting maxParticles=new SliderSetting("РњР°РєСЃ. С‡Р°СЃС‚РёС†",500f,50f,5000f);
    public final BoolSetting noAnimations=new BoolSetting("РћС‚РєР». Р°РЅРёРјР°С†РёРё",true);
    public final BoolSetting noClouds=new BoolSetting("РћС‚РєР». РѕР±Р»Р°РєР°",true);
    public final BoolSetting noFog=new BoolSetting("РћС‚РєР». С‚СѓРјР°РЅ",false);
    public final BoolSetting noShadows=new BoolSetting("РћС‚РєР». С‚РµРЅРё",true);
    public final BoolSetting fastRender=new BoolSetting("Fast Render",true);
    public final BoolSetting noEntityRender=new BoolSetting("Р”Р°Р»СЊРЅРѕСЃС‚СЊ СЃСѓС‰РЅ.",false);
    public final SliderSetting entityDistance=new SliderSetting("Р”РёСЃС‚. СЃСѓС‰РЅ.",64f,16f,256f);
    public final BoolSetting fpsLimit=new BoolSetting("Р›РёРјРёС‚ FPS",false);
    public final SliderSetting fps=new SliderSetting("FPS",144f,30f,360f);
    public final SliderSetting renderDistance=new SliderSetting("Р”РёСЃС‚. СЂРµРЅРґРµСЂР°",8f,2f,32f);
    public final BoolSetting fastGrass=new BoolSetting("Р‘С‹СЃС‚СЂР°СЏ С‚СЂР°РІР°",true);
    public final BoolSetting simpleBlockRender=new BoolSetting("РџСЂРѕСЃС‚РѕР№ СЂРµРЅРґРµСЂ",false);
    public final SliderSetting particleLifetime=new SliderSetting("Р–РёР·РЅСЊ С‡Р°СЃС‚РёС†",1f,0.2f,3f);

    public static boolean active=false;

    public OptimizationModule(){super("Optimization",Category.MISC);
        settings.add(limitParticles);settings.add(maxParticles);settings.add(noAnimations);
        settings.add(noClouds);settings.add(noFog);settings.add(noShadows);settings.add(fastRender);
        settings.add(noEntityRender);settings.add(entityDistance);settings.add(fpsLimit);settings.add(fps);
        settings.add(renderDistance);settings.add(fastGrass);settings.add(simpleBlockRender);
        settings.add(particleLifetime);}

    @Override public void onEnable(){active=true;}
    @Override public void onDisable(){active=false;}

    @Override public void onTick(){
        MinecraftClient mc=MinecraftClient.getInstance();
        if(mc.options==null)return;
        if(fpsLimit.value && mc.options.getMaxFps()!=null){
            mc.options.getMaxFps().setValue((int)fps.value);
        }
        if(renderDistance.value>0 && mc.options.getViewDistance()!=null){
            try {
                mc.options.getViewDistance().setValue((int)renderDistance.value);
            } catch(Exception ignored){}
        }
    }
}
EOF

# ============ РњРРљРЎРРќР« ============
cat > src/main/java/com/krut0/krut0visuals/mixin/GameRendererMixin.java << 'EOF'
package com.krut0.krut0visuals.mixin;
import com.krut0.krut0visuals.module.ModuleManager;
import com.krut0.krut0visuals.module.modules.FovModule;
import net.minecraft.client.render.GameRenderer;
import org.spongepowered.asm.mixin.Mixin;
import org.spongepowered.asm.mixin.injection.At;
import org.spongepowered.asm.mixin.injection.Inject;
import org.spongepowered.asm.mixin.injection.callback.CallbackInfoReturnable;
@Mixin(GameRenderer.class)
public class GameRendererMixin {
    @Inject(method = "getFov", at = @At("RETURN"), cancellable = true)
    private void krut0_fov(CallbackInfoReturnable<Double> cir){
        FovModule f=ModuleManager.get(FovModule.class);
        if(f!=null&&f.enabled) cir.setReturnValue((double)f.fov.value);
    }
}
EOF

cat > src/main/java/com/krut0/krut0visuals/mixin/HeldItemRendererMixin.java << 'EOF'
package com.krut0.krut0visuals.mixin;
import com.krut0.krut0visuals.module.ModuleManager;
import com.krut0.krut0visuals.module.modules.ViewModelModule;
import net.minecraft.client.render.item.HeldItemRenderer;
import net.minecraft.client.util.math.MatrixStack;
import org.spongepowered.asm.mixin.Mixin;
import org.spongepowered.asm.mixin.injection.At;
import org.spongepowered.asm.mixin.injection.Inject;
import org.spongepowered.asm.mixin.injection.callback.CallbackInfo;
@Mixin(HeldItemRenderer.class)
public class HeldItemRendererMixin {
    @Inject(method = "renderFirstPersonItem", at = @At("HEAD"))
    private void krut0_vm(MatrixStack matrices, CallbackInfo ci){
        ViewModelModule m=ModuleManager.get(ViewModelModule.class);
        if(m!=null&&m.enabled){
            matrices.scale(m.scale.value*m.stretchX.value,m.scale.value*m.stretchY.value,m.scale.value);
            matrices.multiply(net.minecraft.util.math.RotationAxis.POSITIVE_X.rotationDegrees(m.rotX.value));
            matrices.multiply(net.minecraft.util.math.RotationAxis.POSITIVE_Y.rotationDegrees(m.rotY.value));
            matrices.multiply(net.minecraft.util.math.RotationAxis.POSITIVE_Z.rotationDegrees(m.rotZ.value));
        }
    }
}
EOF

cat > src/main/java/com/krut0/krut0visuals/mixin/InGameHudMixin.java << 'EOF'
package com.krut0.krut0visuals.mixin;
import com.krut0.krut0visuals.module.ModuleManager;
import com.krut0.krut0visuals.module.modules.FireModule;
import net.minecraft.client.gui.DrawContext;
import net.minecraft.client.gui.hud.InGameHud;
import org.spongepowered.asm.mixin.Mixin;
import org.spongepowered.asm.mixin.injection.At;
import org.spongepowered.asm.mixin.injection.Inject;
import org.spongepowered.asm.mixin.injection.callback.CallbackInfo;
@Mixin(InGameHud.class)
public class InGameHudMixin {
    @Inject(method = "renderFireOverlay", at = @At("HEAD"), cancellable = true)
    private void krut0_fire(DrawContext ctx, CallbackInfo ci){
        FireModule m=ModuleManager.get(FireModule.class);
        if(m!=null&&m.enabled){
            ctx.fill(0,0,ctx.getScaledWindowWidth(),ctx.getScaledWindowHeight(),m.color.value & 0x55FFFFFF);
            ci.cancel();
        }
    }
}
EOF

cat > src/main/java/com/krut0/krut0visuals/mixin/ClientPlayerInteractionMixin.java << 'EOF'
package com.krut0.krut0visuals.mixin;
import com.krut0.krut0visuals.module.ModuleManager;
import net.minecraft.client.network.ClientPlayerInteractionManager;
import net.minecraft.entity.Entity; import net.minecraft.entity.player.PlayerEntity;
import org.spongepowered.asm.mixin.Mixin;
import org.spongepowered.asm.mixin.injection.At;
import org.spongepowered.asm.mixin.injection.Inject;
import org.spongepowered.asm.mixin.injection.callback.CallbackInfo;
@Mixin(ClientPlayerInteractionManager.class)
public class ClientPlayerInteractionMixin {
    @Inject(method = "attackEntity", at = @At("HEAD"))
    private void krut0_attack(PlayerEntity player, Entity target, CallbackInfo ci){
        ModuleManager.onAttack(target);
    }
    @Inject(method = "attackEntity", at = @At("TAIL"))
    private void krut0_kill(PlayerEntity player, Entity target, CallbackInfo ci){
        if(target!=null && target.isDead()) ModuleManager.onKill(target);
    }
}
EOF

cat > src/main/java/com/krut0/krut0visuals/mixin/ParticleManagerMixin.java << 'EOF'
package com.krut0.krut0visuals.mixin;
import com.krut0.krut0visuals.module.ModuleManager;
import com.krut0.krut0visuals.module.modules.OptimizationModule;
import net.minecraft.client.particle.ParticleManager;
import org.spongepowered.asm.mixin.Mixin;
import org.spongepowered.asm.mixin.injection.At;
import org.spongepowered.asm.mixin.injection.Inject;
import org.spongepowered.asm.mixin.injection.callback.CallbackInfo;
@Mixin(ParticleManager.class)
public class ParticleManagerMixin {
    @Inject(method = "addParticle(Lnet/minecraft/particle/ParticleEffect;DDDDDD)V", at = @At("HEAD"), cancellable = true)
    private void krut0_particles(CallbackInfo ci){
        OptimizationModule o=ModuleManager.get(OptimizationModule.class);
        if(o!=null&&o.enabled&&o.noAnimations.value) ci.cancel();
    }
}
EOF

cat > src/main/java/com/krut0/krut0visuals/mixin/WorldRendererMixin.java << 'EOF'
package com.krut0.krut0visuals.mixin;
import com.krut0.krut0visuals.module.ModuleManager;
import com.krut0.krut0visuals.module.modules.OptimizationModule;
import net.minecraft.client.render.WorldRenderer;
import org.spongepowered.asm.mixin.Mixin;
import org.spongepowered.asm.mixin.injection.At;
import org.spongepowered.asm.mixin.injection.Inject;
import org.spongepowered.asm.mixin.injection.callback.CallbackInfo;
@Mixin(WorldRenderer.class)
public class WorldRendererMixin {
    @Inject(method = "renderClouds", at = @At("HEAD"), cancellable = true)
    private void krut0_clouds(CallbackInfo ci){
        OptimizationModule o=ModuleManager.get(OptimizationModule.class);
        if(o!=null&&o.enabled&&o.noClouds.value) ci.cancel();
    }
}
EOF

echo "=== Файлы созданы. Сброка через workflow ==="
