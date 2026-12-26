import SwiftUI
import SceneKit
import Metal
import UIKit

enum QM {
    static let ink = Color(red:0.075,green:0.06,blue:0.135)
    static let panel = Color(red:0.135,green:0.105,blue:0.24)
    static let panel2 = Color(red:0.19,green:0.145,blue:0.31)
    static let violet = Color(red:0.47,green:0.29,blue:0.96)
    static let lavender = Color(red:0.73,green:0.61,blue:1)
    static let ivory = Color(red:0.98,green:0.955,blue:0.90)
    static let mint = Color(red:0.57,green:0.95,blue:0.75)
    static let coral = Color(red:1,green:0.38,blue:0.43)
    static let textMuted = Color(red:0.75,green:0.72,blue:0.84)
    static let gold = Color(red:1,green:0.77,blue:0.25)
    static func color(_ h: UInt32) -> Color {Color(red:Double((h>>16)&255)/255,green:Double((h>>8)&255)/255,blue:Double(h&255)/255)}
    static let skins = [0xF5C6A0,0xDB9A6E,0xA96846,0x73402E,0xB87549,0xE8B28D].map{color(UInt32($0))}
    static let hairs = [0x241719,0x593024,0xA1482A,0xD6A55A,0x3D353B].map{color(UInt32($0))}
    static let clothes = [violet,mint,coral,ivory,color(0x397CBF),color(0x23252C)]
    static let shoes = [ivory,coral,violet,color(0x282534)]
}
struct QMButton: View {
    var title: String
    var icon: String? = nil
    var kind: Kind = .primary
    var enabled = true
    var action: () -> Void
    enum Kind {case primary, light, outline, mint, coral}
    private var bg: Color {switch kind {case .primary:return QM.violet;case .light:return QM.ivory;case .outline:return QM.panel;case .mint:return QM.mint;case .coral:return QM.coral}}
    private var fg: Color {switch kind{case .light,.mint:return QM.ink;case .coral:return QM.ink;default:return QM.ivory}}
    var body: some View {
        Button(action:action) {
            HStack(spacing:9) {
                if let icon {Image(systemName:icon).font(.system(size:19,weight:.bold))}
                Text(title).font(.system(.headline,design:.rounded,weight:.heavy)).multilineTextAlignment(.center)
            }.frame(maxWidth:.infinity).padding(.vertical,17).padding(.horizontal,12)
                .foregroundStyle(fg).background(bg,in:RoundedRectangle(cornerRadius:23))
                .overlay { if kind == .outline {RoundedRectangle(cornerRadius:23).stroke(QM.lavender.opacity(0.55),lineWidth:1)} }
                .opacity(enabled ? 1:0.4)
        }.buttonStyle(QMPressStyle()).disabled(!enabled)
    }
}
struct QMPressStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) var reduceMotion
    func makeBody(configuration:Configuration) -> some View {
        configuration.label
            .scaleEffect(!reduceMotion && configuration.isPressed ? 0.975:1)
            .opacity(configuration.isPressed ? 0.90:1)
            .animation(reduceMotion ? nil:.easeOut(duration:0.14),value:configuration.isPressed)
    }
}
struct QMTitle: View {
    let title: String
    var detail: String? = nil
    var body: some View {
        VStack(spacing:7) {
            Text(title).font(.system(.largeTitle,design:.rounded,weight:.black)).foregroundStyle(QM.ivory).multilineTextAlignment(.center)
            if let detail {Text(detail).font(.system(.subheadline,design:.rounded,weight:.medium)).multilineTextAlignment(.center).foregroundStyle(QM.textMuted)}
        }.frame(maxWidth:.infinity)
    }
}
struct Wordmark: View {
    var body: some View {
        VStack(spacing:-5){
            Text("QUI").font(.system(size:62,weight:.black,design:.rounded)).foregroundStyle(QM.ivory).rotationEffect(.degrees(-5))
            Text("MENT ?").font(.system(size:50,weight:.black,design:.rounded)).foregroundStyle(QM.ivory)
                .padding(.horizontal,18).padding(.vertical,4).background(QM.violet,in:RoundedRectangle(cornerRadius:25)).rotationEffect(.degrees(-5))
        }.accessibilityLabel("Qui ment ?").accessibilityAddTraits(.isHeader)
    }
}
struct Panel<Content:View>:View {
    @ViewBuilder var content: Content
    var body: some View {
        content.padding(15).background(QM.panel,in:RoundedRectangle(cornerRadius:24))
            .overlay{RoundedRectangle(cornerRadius:24).stroke(QM.lavender.opacity(0.15),lineWidth:1)}
    }
}
// SceneKit builds and lights each editable 3D model once per appearance.
// Cached transparent portraits let SwiftUI animate composited layers without
// a continuously rendering SCNView in every list cell, editor or game stage.
struct AvatarFigure: View {
    var avatar: Avatar
    var expression: Expression = .smile
    var animated = true
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var portrait: UIImage?
    @State private var breathe = false
    @State private var reaction = false
    enum Expression: String, Sendable {case smile, secret, surprised, laugh}
    private var key: String { AvatarPortraits.key(avatar, expression) }
    private var shouldAnimate: Bool { animated && !reduceMotion }
    var body: some View {
        Group {
            if let portrait {
                Image(uiImage:portrait).resizable().interpolation(.high).scaledToFit()
                    .scaleEffect(x:1,y:shouldAnimate && breathe ? 1.022:1,anchor:.bottom)
                    .rotationEffect(.degrees(shouldAnimate && breathe ? 1.4:-0.8),anchor:.bottom)
                    .offset(y:shouldAnimate && reaction ? -5:0)
            } else {
                ProgressView().tint(QM.lavender)
            }
        }
        .aspectRatio(200/256,contentMode:.fit)
        .accessibilityHidden(true).allowsHitTesting(false)
        .task(id:key) {
            let rendered = await AvatarPortraits.render(avatar, expression)
            guard !Task.isCancelled else {return}
            portrait = rendered
            if shouldAnimate && (expression == .laugh || expression == .surprised) {
                withAnimation(.spring(response:0.22,dampingFraction:0.72)) {reaction=true}
                try? await Task.sleep(nanoseconds:140_000_000)
                guard !Task.isCancelled else {return}
                withAnimation(.spring(response:0.30,dampingFraction:0.74)){reaction=false}
            }
        }
        .onAppear { startBreathing() }
        .onChange(of:shouldAnimate) { _,_ in startBreathing() }
    }
    private func startBreathing() {
        var transaction=Transaction(animation:nil)
        transaction.disablesAnimations=true
        withTransaction(transaction) {breathe=false;reaction=false}
        if shouldAnimate {
            withAnimation(.easeInOut(duration:1.55).repeatForever(autoreverses:true)){breathe=true}
        }
    }
}
private enum AvatarPortraits {
    private static let queue=DispatchQueue(label:"com.yaro.quiment.portraits",qos:.userInitiated)
    private static let cache:NSCache<NSString,UIImage> = {
        let c=NSCache<NSString,UIImage>();c.totalCostLimit=40*1024*1024;c.countLimit=45;return c
    }()
    static func key(_ raw:Avatar,_ expression:AvatarFigure.Expression)->String {
        let a=raw.sanitized
        return [a.skin,a.hair,a.hairColor,a.outfit,a.color,a.shoes,a.accessory].map(String.init).joined(separator:"-")+"-"+expression.rawValue
    }
    static func render(_ raw:Avatar,_ expression:AvatarFigure.Expression) async -> UIImage? {
        let a=raw.sanitized, k=key(a,expression) as NSString
        if let hit=cache.object(forKey:k){return hit}
        return await withCheckedContinuation { continuation in
            queue.async {
                if let hit=cache.object(forKey:k){continuation.resume(returning:hit);return}
                autoreleasepool {
                    guard let device=MTLCreateSystemDefaultDevice() else {continuation.resume(returning:nil);return}
                    let renderer=SCNRenderer(device:device,options:nil)
                    let (scene,camera,_)=AvatarSculpture.build(a,expression:expression)
                    renderer.scene=scene;renderer.pointOfView=camera
                    renderer.autoenablesDefaultLighting=false
                    let size=CGSize(width:400,height:512)
                    let image=renderer.snapshot(atTime:0,with:size,antialiasingMode:.multisampling2X)
                    cache.setObject(image,forKey:k,cost:400*512*4)
                    renderer.scene=nil
                    continuation.resume(returning:image)
                }
            }
        }
    }
}
private enum AvatarSculpture {
    static func build(_ raw:Avatar, expression:AvatarFigure.Expression) -> (SCNScene,SCNNode,SCNNode) {
        let a=raw.sanitized, scene=SCNScene(), figure=SCNNode()
        scene.background.contents=UIColor.clear
        scene.rootNode.addChildNode(figure)
        figure.eulerAngles.y = -0.10
        func ui(_ c:Color)->UIColor { UIColor(c) }
        let skin=ui(QM.skins[a.skin]), hair=ui(QM.hairs[a.hairColor]), cloth=ui(QM.clothes[a.color]), shoe=ui(QM.shoes[a.shoes])
        let silk=UIColor(red:0.97,green:0.94,blue:0.88,alpha:1)
        let ink=UIColor(red:0.15,green:0.11,blue:0.23,alpha:1)
        let lip=UIColor(red:0.34,green:0.095,blue:0.12,alpha:1)
        let pink=UIColor(red:0.84,green:0.39,blue:0.36,alpha:1)
        let pants=a.outfit == 2 ? UIColor(red:0.70,green:0.51,blue:0.37,alpha:1):UIColor(red:0.22,green:0.16,blue:0.33,alpha:1)
        func material(_ color:UIColor, shine:CGFloat=0.25)->SCNMaterial {
            let m=SCNMaterial()
            m.lightingModel = .blinn
            m.diffuse.contents=color; m.specular.contents=UIColor(white:0.25,alpha:1);m.shininess=shine*0.7
            m.metalness.contents=0.0
            return m
        }
        @discardableResult func ell(_ parent:SCNNode,_ name:String,_ p:SCNVector3,_ sx:Float,_ sy:Float,_ sz:Float,_ color:UIColor,shine:CGFloat=0.25)->SCNNode {
            let geo=SCNSphere(radius:1);geo.segmentCount=16;geo.materials=[material(color,shine:shine)]
            let n=SCNNode(geometry:geo);n.name=name;n.position=p;n.scale=SCNVector3(sx,sy,sz);parent.addChildNode(n);return n
        }
        @discardableResult func box(_ parent:SCNNode,_ name:String,_ p:SCNVector3,_ w:CGFloat,_ h:CGFloat,_ d:CGFloat,_ corner:CGFloat,_ col:UIColor)->SCNNode {
            let g=SCNBox(width:w,height:h,length:d,chamferRadius:corner);g.materials=[material(col)]
            let n=SCNNode(geometry:g);n.name=name;n.position=p;parent.addChildNode(n);return n
        }
        func limb(_ parent:SCNNode,_ name:String,_ from:SCNVector3,_ to:SCNVector3,_ radius:CGFloat,_ col:UIColor) {
            let dx=to.x-from.x,dy=to.y-from.y,dz=to.z-from.z
            let length=CGFloat(sqrt(dx*dx+dy*dy+dz*dz))
            let g=SCNCapsule(capRadius:radius,height:length+radius*2);g.radialSegmentCount=12;g.heightSegmentCount=4;g.materials=[material(col)]
            let n=SCNNode(geometry:g);n.name=name
            n.position=SCNVector3((from.x+to.x)/2,(from.y+to.y)/2,(from.z+to.z)/2)
            // Capsule is aligned to its local y axis; look from its centre along z, then rotate.
            n.look(at:to,up:SCNVector3(0,0,1),localFront:SCNVector3(0,1,0))
            parent.addChildNode(n)
        }
        func torus(_ parent:SCNNode,_ name:String,_ at:SCNVector3,_ radius:CGFloat,_ pipe:CGFloat,_ col:UIColor) {
            let g=SCNTorus(ringRadius:radius,pipeRadius:pipe);g.ringSegmentCount=20;g.pipeSegmentCount=8;g.materials=[material(col,shine:0.65)]
            let n=SCNNode(geometry:g);n.name=name;n.position=at;n.eulerAngles.x=Float.pi/2;parent.addChildNode(n)
        }
        // Sneakers with sole, toe volume and laces; trousers with tailored cuffs.
        for sign in [Float(-1),Float(1)] {
            let x=sign*0.25
            ell(figure,"sole",SCNVector3(x,0.12,0.11),0.255,0.08,0.39,silk)
            ell(figure,"shoe",SCNVector3(x,0.23,0.11),0.25,0.15,0.37,shoe)
            ell(figure,"toe",SCNVector3(x,0.22,0.34),0.20,0.11,0.16,silk)
            for i in 0..<3 {
                box(figure,"lace",SCNVector3(x,0.34,0.12+Float(i)*0.065),0.21,0.023,0.034,0.01,silk)
            }
            limb(figure,"trouser",SCNVector3(x*1.12,0.39,0),SCNVector3(x,1.20,0),0.20,pants)
            ell(figure,"cuff",SCNVector3(x*1.12,0.42,0),0.216,0.085,0.205,pants)
        }
        ell(figure,"hips",SCNVector3(0,1.24,0),0.49,0.27,0.27,pants)
        // Sculpted torso and layered garment detailing.
        ell(figure,"torso",SCNVector3(0,1.70,0),0.56,0.65,0.34,cloth)
        ell(figure,"neck",SCNVector3(0,2.25,0),0.21,0.25,0.21,skin)
        if a.outfit==1 {
            ell(figure,"undershirt",SCNVector3(0,1.75,0.28),0.27,0.51,0.12,silk)
            for sign in [Float(-1),Float(1)] {
                let lapel=ell(figure,"jacket lapel",SCNVector3(sign*0.23,1.96,0.36),0.16,0.25,0.05,cloth)
                lapel.eulerAngles.z=sign*0.35
                box(figure,"pocket",SCNVector3(sign*0.34,1.52,0.26),0.19,0.035,0.04,0.015,ink.withAlphaComponent(0.7))
            }
        } else if a.outfit == 2 {
            box(figure,"button placket",SCNVector3(0,1.70,0.33),0.065,0.83,0.04,0.02,cloth)
            for i in 0..<4 {ell(figure,"button",SCNVector3(0,1.40+Float(i)*0.17,0.37),0.038,0.038,0.022,silk)}
        } else if a.outfit == 3 {
            ell(figure,"hood",SCNVector3(0,2.15,-0.17),0.40,0.36,0.34,cloth)
            for sign in [Float(-1),Float(1)] {limb(figure,"drawstring",SCNVector3(sign*0.12,2.02,0.34),SCNVector3(sign*0.14,1.72,0.34),0.022,silk)}
            ell(figure,"pouch",SCNVector3(0,1.44,0.31),0.26,0.13,0.045,cloth)
        } else {
            ell(figure,"collar",SCNVector3(0,2.13,0.18),0.26,0.105,0.14,silk)
            box(figure,"seam",SCNVector3(0,1.48,0.32),0.27,0.036,0.03,0.015,silk)
        }
        // Dynamic expression-linked arm pose.
        for sign in [Float(-1),Float(1)] {
            let b=SCNVector3(sign*0.47,2.00,0)
            let elbow=SCNVector3(sign*0.60,1.54,0.035)
            let palm:SCNVector3
            switch expression {
            case .surprised: palm=SCNVector3(sign*0.64,2.54,0.36)
            case .laugh: palm=SCNVector3(sign*0.70,1.85,0.48)
            case .secret: palm=SCNVector3(sign == 1 ? 0.19:-0.57,sign == 1 ? 2.64:1.38,0.52)
            case .smile: palm=SCNVector3(sign*0.56,1.32,0.11)
            }
            limb(figure,"sleeve",b,elbow,0.17,cloth)
            limb(figure,"forearm",elbow,palm,0.125,skin)
            ell(figure,"hand",palm,0.16,0.19,0.13,skin)
            ell(figure,"thumb",SCNVector3(palm.x-sign*0.10,palm.y+0.02,palm.z+0.10),0.08,0.12,0.075,skin)
        }
        // Broad expressive face, cheek volumes, nose, lips and independently shaped eyes.
        let head=SCNNode();head.position=SCNVector3(0,2.92,0);figure.addChildNode(head)
        if expression == .secret {head.eulerAngles.z = -0.07}
        if expression == .laugh {head.eulerAngles.z = 0.09}
        ell(head,"cranium",SCNVector3(0,0.05,-0.02),0.76,0.83,0.64,skin,shine:0.39)
        ell(head,"jaw",SCNVector3(0,-0.39,0.17),0.57,0.40,0.48,skin,shine:0.42)
        for sign in [Float(-1),Float(1)] {
            ell(head,"ear",SCNVector3(sign*0.73,-0.08,-0.01),0.15,0.23,0.18,skin)
            ell(head,"inner ear",SCNVector3(sign*0.775,-0.08,0.105),0.06,0.14,0.05,pink,shine:0.2)
            ell(head,"cheek",SCNVector3(sign*0.37,-0.25,0.46),0.26,0.24,0.14,skin,shine:0.46)
            let eyeY:Float=0.10+(expression == .surprised ? 0.04:0)
            if expression == .laugh {
                let e=ell(head,"closed happy eye",SCNVector3(sign*0.29,eyeY,0.585),0.17,0.045,0.055,ink)
                e.eulerAngles.z=sign*0.13
            } else {
                ell(head,"eye white",SCNVector3(sign*0.29,eyeY,0.57),0.23,expression == .surprised ? 0.23:0.19,0.13,silk,shine:0.55)
                let shift:Float=expression == .secret ? -0.060:0.025
                ell(head,"iris",SCNVector3(sign*0.29+shift,eyeY,0.685),0.115,0.13,0.048,UIColor(red:0.32,green:0.20,blue:0.12,alpha:1),shine:0.70)
                ell(head,"pupil",SCNVector3(sign*0.29+shift,eyeY,0.73),0.064,0.079,0.022,ink,shine:0.78)
                ell(head,"catchlight",SCNVector3(sign*0.29+shift-0.025,eyeY+0.047,0.75),0.030,0.030,0.009,.white,shine:0.85)
            }
            let brow=ell(head,"raised brow",SCNVector3(sign*0.30,expression == .surprised ? 0.42:0.33,0.50),0.19,0.065,0.07,hair)
            brow.eulerAngles.z=sign*(expression == .secret ? 0.22:0.09)
        }
        ell(head,"nose bridge",SCNVector3(0,-0.055,0.60),0.115,0.16,0.16,skin,shine:0.55)
        ell(head,"nose tip",SCNVector3(0,-0.15,0.73),0.16,0.11,0.14,skin,shine:0.55)
        let mouthWide:Float=expression == .surprised ? 0.16:(expression == .laugh ? 0.36:0.30)
        let mouthHigh:Float=expression == .surprised ? 0.18:(expression == .laugh ? 0.16:0.10)
        ell(head,"lips",SCNVector3(0,-0.39,0.58),mouthWide+0.035,mouthHigh+0.027,0.075,lip)
        ell(head,"mouth",SCNVector3(0,-0.39,0.638),mouthWide,mouthHigh,0.032,ink)
        if expression != .surprised {
            ell(head,"upper teeth",SCNVector3(0,-0.35,0.66),mouthWide*0.82,0.043,0.02,silk,shine:0.45)
        }
        if expression == .laugh || expression == .surprised {
            ell(head,"tongue",SCNVector3(0,-0.39-mouthHigh*0.48,0.659),mouthWide*0.48,0.045,0.018,pink)
        }
        // Each hairstyle uses genuinely different volumetric geometry, not an overlay icon.
        let volume:Float = a.hair==4 ? 1.24:1.0
        if a.hair==3 || a.hair==4 {
            ell(head,"back hair",SCNVector3(0,0.12,-0.30),0.80*volume,0.88,0.49,hair)
        }
        ell(head,"hair cap",SCNVector3(0,0.49,-0.09),0.77*volume,0.47*volume,0.61,hair)
        if a.hair == 1 || a.hair == 4 {
            let rows=a.hair==4 ? 4:3
            for row in 0..<rows {
                let count=a.hair==4 ? 9:7
                for i in 0..<count {
                    let t=Float(i)/Float(count-1),angle=Float.pi*(0.1+0.8*t),r:Float=(a.hair==4 ? 0.82:0.64)
                    let x=cos(angle)*r*volume
                    let y=0.40+sin(angle)*0.42+Float(row)*0.07
                    let z=0.24-Float(row)*0.21
                    let sz:Float = a.hair==4 ? 0.24:0.17
                    ell(head,"curl",SCNVector3(x,y,z),sz,sz*0.95,sz,hair,shine:0.37)
                }
            }
        } else if a.hair==3 {
            for sign in [Float(-1),Float(1)] {
                for strand in 0..<3 {
                    let x=sign*(0.67+Float(strand)*0.09)
                    for i in 0..<7 {
                        ell(head,"braid",SCNVector3(x,0.43-Float(i)*0.19,-0.08+Float(strand)*0.045),0.12,0.14,0.12,hair)
                    }
                    ell(head,"braid bead",SCNVector3(x,-0.72,-0.02+Float(strand)*0.045),0.115,0.07,0.115,ui(QM.gold),shine:0.68)
                }
            }
        } else {
            for i in 0..<5 {
                let x:Float = -0.48+Float(i)*0.24
                let tuft=ell(head,"swept hair",SCNVector3(x,0.67+Float(i)*0.012,0.27),a.hair==2 ? 0.26:0.20,a.hair==2 ? 0.31:0.19,0.30,hair,shine:0.43)
                tuft.eulerAngles.z = a.hair==2 ? -0.52:0.08
            }
        }
        if a.accessory==1 {
            for sign in [Float(-1),Float(1)] {torus(head,"glasses",SCNVector3(sign*0.29,0.11,0.76),0.224,0.028,ink)}
            box(head,"glasses bridge",SCNVector3(0,0.12,0.75),0.16,0.045,0.04,0.018,ink)
        } else if a.accessory==2 {
            for sign in [Float(-1),Float(1)] {torus(head,"earring",SCNVector3(sign*0.79,-0.27,0.08),0.15,0.038,ui(QM.gold))}
        } else if a.accessory==3 {
            ell(head,"cap crown",SCNVector3(0,0.70,-0.04),0.82,0.30,0.65,cloth)
            ell(head,"cap brim",SCNVector3(0,0.54,0.48),0.66,0.055,0.45,cloth)
        }
        // Soft studio-style native lights, no external textures.
        let camera=SCNNode();camera.camera=SCNCamera();camera.camera?.usesOrthographicProjection=true
        camera.camera?.orthographicScale=2.27;camera.camera?.zNear=0.1;camera.camera?.zFar=30
        camera.position=SCNVector3(0,1.98,9)
        camera.look(at:SCNVector3(0,1.98,0));scene.rootNode.addChildNode(camera)
        func light(_ type:SCNLight.LightType,_ at:SCNVector3,_ intensity:CGFloat,_ color:UIColor){
            let n=SCNNode();n.light=SCNLight();n.light?.type=type;n.light?.intensity=intensity;n.light?.color=color;n.position=at
            if type != .ambient {n.look(at:SCNVector3(0,2.0,0))}
            scene.rootNode.addChildNode(n)
        }
        light(.ambient,SCNVector3(0,0,0),430,UIColor(white:0.87,alpha:1))
        light(.directional,SCNVector3(-3.2,5.4,6),950,UIColor(red:1,green:0.91,blue:0.81,alpha:1))
        light(.directional,SCNVector3(4,3.8,4),490,UIColor(red:0.81,green:0.86,blue:1,alpha:1))
        light(.directional,SCNVector3(3,4,-4),600,UIColor(red:0.75,green:0.67,blue:1,alpha:1))
        return (scene,camera,figure)
    }
}
struct AvatarBadge: View {
    var player: Player
    var size: CGFloat = 62
    var body: some View {
        ZStack {
            Circle().fill(QM.panel2).overlay{Circle().stroke(QM.lavender.opacity(0.4),lineWidth:1)}
            AvatarFigure(avatar:player.profile.avatar,animated:false).frame(width:size*0.94,height:size*1.25).offset(y:size*0.20)
        }.frame(width:size,height:size).clipShape(Circle()).opacity(player.online ? 1:0.45).accessibilityHidden(true)
    }
}
