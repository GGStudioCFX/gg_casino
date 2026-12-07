(()=>{"use strict";const oe=window.GGS=window.GGS||{},R=(l,v,E)=>l<v?v:l>E?E:l,U=(l,v,E)=>l+(v-l)*E,ne={outCubic:l=>1-Math.pow(1-R(l,0,1),3),inOutCubic:l=>(l=R(l,0,1),l<.5?4*l*l*l:1-Math.pow(-2*l+2,3)/2),outBack:(l,v=1.70158)=>(l=R(l,0,1)-1,l*l*((v+1)*l+v)+1),outElastic:l=>(l=R(l,0,1),l===0||l===1?l:Math.pow(2,-10*l)*Math.sin((l*10-.75)*(2*Math.PI/3))+1),outExpo:l=>(l=R(l,0,1),l===1?1:1-Math.pow(2,-10*l)),inExpo:l=>(l=R(l,0,1),l===0?0:Math.pow(2,10*l-10)),outQuint:l=>1-Math.pow(1-R(l,0,1),5),spring:(l,v=9,E=4.5)=>(l=Math.max(0,l),1-Math.exp(-E*l)*Math.cos(v*l))};function q(l){let v=l>>>0||1;return()=>(v^=v<<13,v>>>=0,v^=v>>>17,v^=v<<5,v>>>=0,v/4294967296)}const ie=`#version 300 es
  precision highp float;
  layout(location=0) in vec4 aRect;
  layout(location=1) in vec4 aXf;
  layout(location=2) in vec4 aUv;
  layout(location=3) in vec4 aCol;
  layout(location=4) in vec4 aEx;
  layout(location=5) in vec4 aEx2;
  uniform vec2 uView;
  out vec2 vUv; out vec2 vQ; out vec4 vCol; out vec4 vEx; out vec4 vEx2; out float vShine;
  void main(){
    int id = gl_VertexID;
    vec2 q = vec2(float(id & 1), float((id >> 1) & 1));
    vec2 local = (q - aXf.xy) * aRect.zw;
    local += vec2(local.y * aEx.z, local.x * aEx.w);
    float c = cos(aXf.z), s = sin(aXf.z);
    vec2 p = aRect.xy + vec2(local.x * c - local.y * s, local.x * s + local.y * c);
    gl_Position = vec4(p.x / uView.x * 2.0 - 1.0, 1.0 - p.y / uView.y * 2.0, 0.0, 1.0);
    vUv = mix(aUv.xy, aUv.zw, q);
    vQ = q; vCol = aCol; vEx = aEx; vEx2 = aEx2; vShine = aXf.w;
  }`,ce=`#version 300 es
  precision highp float;
  uniform sampler2D uTex;
  in vec2 vUv; in vec2 vQ; in vec4 vCol; in vec4 vEx; in vec4 vEx2; in float vShine;
  out vec4 o;
  void main(){
    vec4 t = texture(uTex, vUv);
    vec4 c = t * vCol;
    if (vEx.y > 0.0) c.rgb += vCol.rgb * t.a * vEx.y;
    if (vShine >= 0.0) {
      float d = (vQ.x + vQ.y) * 0.5 - (vShine * 1.6 - 0.3);
      float w = max(vEx.x, 0.001);
      float b = exp(-d * d / (w * w)) * t.a;
      c.rgb += vEx2.rgb * b * vCol.a;
    }
    o = c;
  }`,le=`#version 300 es
  precision highp float;
  uniform vec4 uRect; uniform vec2 uView;
  out vec2 vUv; out vec2 vPx;
  void main(){
    vec2 q = vec2(float(gl_VertexID & 1), float((gl_VertexID >> 1) & 1));
    vec2 p = uRect.xy + q * uRect.zw;
    gl_Position = vec4(p.x / uView.x * 2.0 - 1.0, 1.0 - p.y / uView.y * 2.0, 0.0, 1.0);
    vUv = q; vPx = q * uRect.zw;
  }`,ue=`#version 300 es
  precision highp float;
  in vec2 vUv; in vec2 vPx; out vec4 o;
  uniform float uTime; uniform vec2 uRes;
  uniform sampler2D uTex0, uTex1, uTex2, uTex3;
  #define PI 3.14159265
  #define TAU 6.2831853
  #define TUV vec2(vUv.x, 1.0 - vUv.y)
  vec4 targetAt(sampler2D s, vec2 uv){ return texture(s, vec2(uv.x, 1.0 - uv.y)); }
  float sat(float x){ return clamp(x, 0.0, 1.0); }
  mat2 rot2(float a){ float c = cos(a), s = sin(a); return mat2(c, -s, s, c); }
  float hash12(vec2 p){ vec3 p3 = fract(vec3(p.xyx) * .1031); p3 += dot(p3, p3.yzx + 33.33); return fract((p3.x + p3.y) * p3.z); }
  vec2 hash22(vec2 p){ vec3 p3 = fract(vec3(p.xyx) * vec3(.1031, .1030, .0973)); p3 += dot(p3, p3.yzx + 33.33); return fract((p3.xx + p3.yz) * p3.zy); }
  float noise(vec2 p){ vec2 i = floor(p), f = fract(p); vec2 u = f * f * (3.0 - 2.0 * f);
    return mix(mix(hash12(i), hash12(i + vec2(1, 0)), u.x), mix(hash12(i + vec2(0, 1)), hash12(i + vec2(1, 1)), u.x), u.y); }
  vec3 _perm(vec3 x){ return mod(((x * 34.0) + 1.0) * x, 289.0); }
  float snoise(vec2 v){
    const vec4 C = vec4(0.211324865405187, 0.366025403784439, -0.577350269189626, 0.024390243902439);
    vec2 i = floor(v + dot(v, C.yy)); vec2 x0 = v - i + dot(i, C.xx);
    vec2 i1 = (x0.x > x0.y) ? vec2(1.0, 0.0) : vec2(0.0, 1.0);
    vec4 x12 = x0.xyxy + C.xxzz; x12.xy -= i1; i = mod(i, 289.0);
    vec3 p = _perm(_perm(i.y + vec3(0.0, i1.y, 1.0)) + i.x + vec3(0.0, i1.x, 1.0));
    vec3 m = max(0.5 - vec3(dot(x0, x0), dot(x12.xy, x12.xy), dot(x12.zw, x12.zw)), 0.0); m = m * m; m = m * m;
    vec3 x = 2.0 * fract(p * C.www) - 1.0; vec3 h = abs(x) - 0.5; vec3 ox = floor(x + 0.5); vec3 a0 = x - ox;
    m *= 1.79284291400159 - 0.85373472095314 * (a0 * a0 + h * h);
    vec3 g; g.x = a0.x * x0.x + h.x * x0.y; g.yz = a0.yz * x12.xz + h.yz * x12.yw;
    return 130.0 * dot(m, g); }
  float fbm(vec2 p){ float a = 0.5, s = 0.0; for (int i = 0; i < 5; i++){ s += a * noise(p); p = p * 2.03 + vec2(17.1, 9.2); a *= 0.5; } return s; }
  float fbm3(vec2 p, int oct){ float a = 0.5, s = 0.0; for (int i = 0; i < 8; i++){ if (i >= oct) break; s += a * snoise(p); p = p * 2.01 + vec2(5.3, 1.7); a *= 0.5; } return s; }
  vec2 voronoi(vec2 p){ vec2 n = floor(p), f = fract(p); float f1 = 8.0, f2 = 8.0;
    for (int j = -1; j <= 1; j++) for (int i = -1; i <= 1; i++){ vec2 g = vec2(i, j); vec2 r = g + hash22(n + g) - f; float d = dot(r, r);
      if (d < f1){ f2 = f1; f1 = d; } else if (d < f2) f2 = d; }
    return sqrt(vec2(f1, f2)); }
  vec3 hsv2rgb(vec3 c){ vec3 p = abs(fract(c.xxx + vec3(1.0, 2.0 / 3.0, 1.0 / 3.0)) * 6.0 - 3.0); return c.z * mix(vec3(1.0), clamp(p - 1.0, 0.0, 1.0), c.y); }
  vec3 aces(vec3 x){ return clamp((x * (2.51 * x + 0.03)) / (x * (2.43 * x + 0.59) + 0.14), 0.0, 1.0); }
  `,se=`
  uniform float uThreshold, uKnee;
  void main(){
    vec3 c = texture(uTex0, TUV).rgb;
    float b = max(c.r, max(c.g, c.b));
    float soft = clamp(b - uThreshold + uKnee, 0.0, 2.0 * uKnee);
    soft = soft * soft / (4.0 * uKnee + 1e-4);
    float w = max(soft, b - uThreshold) / max(b, 1e-4);
    o = vec4(c * w, 1.0);
  }`,fe=`
  uniform vec2 uTexel;
  void main(){
    vec2 h = uTexel * 0.5, uv = TUV;
    vec3 s = texture(uTex0, uv).rgb * 4.0;
    s += texture(uTex0, uv - h).rgb; s += texture(uTex0, uv + h).rgb;
    s += texture(uTex0, uv + vec2(h.x, -h.y)).rgb; s += texture(uTex0, uv - vec2(h.x, -h.y)).rgb;
    o = vec4(s / 8.0, 1.0);
  }`,ve=`
  uniform vec2 uTexel; uniform float uRadius;
  void main(){
    vec2 h = uTexel * 0.5 * uRadius, vT = TUV;
    vec3 s = texture(uTex0, vT + vec2(-h.x * 2.0, 0.0)).rgb;
    s += texture(uTex0, vT + vec2(-h.x, h.y)).rgb * 2.0;
    s += texture(uTex0, vT + vec2(0.0, h.y * 2.0)).rgb;
    s += texture(uTex0, vT + vec2(h.x, h.y)).rgb * 2.0;
    s += texture(uTex0, vT + vec2(h.x * 2.0, 0.0)).rgb;
    s += texture(uTex0, vT + vec2(h.x, -h.y)).rgb * 2.0;
    s += texture(uTex0, vT + vec2(0.0, -h.y * 2.0)).rgb;
    s += texture(uTex0, vT + vec2(-h.x, -h.y)).rgb * 2.0;
    o = vec4(s / 12.0, 1.0);
  }`,xe=`
  uniform float uBloom, uExposure, uTonemap, uSat, uContrast, uVignette, uAberr, uGrain, uHasBloom;
  uniform vec3 uGrade;
  void main(){
    vec2 uv = TUV;
    vec2 d = uv - 0.5;
    vec3 c;
    if (uAberr > 0.0) {
      vec2 off = d * uAberr / uRes * 2.0;
      c = vec3(texture(uTex0, uv + off).r, texture(uTex0, uv).g, texture(uTex0, uv - off).b);
    } else c = texture(uTex0, uv).rgb;
    if (uHasBloom > 0.0) c += texture(uTex1, uv).rgb * uBloom;
    c *= uExposure * uGrade;
    if (uTonemap > 0.0) c = aces(c);
    float l = dot(c, vec3(0.2126, 0.7152, 0.0722));
    c = mix(vec3(l), c, uSat);
    c = (c - 0.5) * uContrast + 0.5;
    if (uVignette > 0.0) c *= 1.0 - uVignette * smoothstep(0.25, 0.95, length(d * vec2(1.0, uRes.y / uRes.x * 0.6 + 0.4)));
    if (uGrain > 0.0) c += (hash12(vPx + fract(uTime * 13.7) * 311.0) - 0.5) * uGrain;
    o = vec4(clamp(c, 0.0, 1.0), 1.0);
  }`,de=`
  uniform float uSpan, uShade, uBlur, uSpec, uScroll; uniform vec4 uCrop;
  void main(){
    float y = vUv.y * 2.0 - 1.0;
    float a = asin(clamp(y * sin(uSpan * 0.5), -1.0, 1.0));
    float v = 0.5 + a / uSpan + uScroll;
    vec2 base = vec2(mix(uCrop.x, uCrop.z, vUv.x), 0.0);
    vec4 c = vec4(0.0);
    if (uBlur > 0.001) {
      for (int i = 0; i < 12; i++) {
        float k = (float(i) / 11.0 - 0.5) * uBlur * 0.18;
        c += texture(uTex0, vec2(base.x, mix(uCrop.y, uCrop.w, fract(v + k))));
      }
      c /= 12.0;
    } else c = texture(uTex0, vec2(base.x, mix(uCrop.y, uCrop.w, fract(v))));
    float lit = mix(1.0, cos(a) * cos(a), uShade);
    float spec = exp(-pow((y + 0.35) * 3.2, 2.0)) * uSpec;
    c.rgb = c.rgb * lit + spec * c.a;
    o = c;
  }`;function pe(l,v,E={}){const g=document.createElement("canvas");g.width=l,g.height=v;const e=g.getContext("webgl2",{alpha:!1,premultipliedAlpha:!0,antialias:!1,depth:!1,stencil:!1,preserveDrawingBuffer:!0}),u={ok:!!e,canvas:g,gl:e,W:l,H:v,now:0,dt:0,lost:!1};if(!e)return console.error("[gg_casino] screen: WebGL2 is not available"),u;g.addEventListener("webglcontextlost",t=>{t.preventDefault(),u.lost=!0,u.ok=!1});const he=E.hdr!==!1&&!!e.getExtension("EXT_color_buffer_float");e.getExtension("OES_texture_float_linear");const L=E.clear||[0,0,0,1];function $(t,r){const a=e.createShader(t);if(e.shaderSource(a,r),e.compileShader(a),!e.getShaderParameter(a,e.COMPILE_STATUS)){const c=e.getShaderInfoLog(a),i=r.split(`
`).map((o,n)=>`${n+1}: ${o}`).join(`
`);throw console.error(`[gg_casino] screen: shader: ${c}
${i}`),new Error(`[gg_casino] screen: shader: ${c}`)}return a}function K(t,r){const a=e.createProgram();if(e.attachShader(a,$(e.VERTEX_SHADER,t)),e.attachShader(a,$(e.FRAGMENT_SHADER,r)),e.linkProgram(a),!e.getProgramParameter(a,e.LINK_STATUS))throw new Error(`[gg_casino] screen: link: ${e.getProgramInfoLog(a)}`);const c={},i=e.getProgramParameter(a,e.ACTIVE_UNIFORMS);for(let o=0;o<i;o++){const n=e.getActiveUniform(a,o);c[n.name.replace(/\[0\]$/,"")]={loc:e.getUniformLocation(a,n.name),type:n.type}}return{p:a,uni:c}}function j(t,r,a={}){const c=e.createTexture();return e.bindTexture(e.TEXTURE_2D,c),e.texParameteri(e.TEXTURE_2D,e.TEXTURE_WRAP_S,a.repeat?e.REPEAT:e.CLAMP_TO_EDGE),e.texParameteri(e.TEXTURE_2D,e.TEXTURE_WRAP_T,a.repeat?e.REPEAT:e.CLAMP_TO_EDGE),e.texParameteri(e.TEXTURE_2D,e.TEXTURE_MAG_FILTER,a.nearest?e.NEAREST:e.LINEAR),e.texParameteri(e.TEXTURE_2D,e.TEXTURE_MIN_FILTER,a.nearest?e.NEAREST:e.LINEAR),{t:c,w:t,h:r,flip:!1,u0:0,v0:0,u1:1,v1:1}}function Q(t,r,a={}){return e.bindTexture(e.TEXTURE_2D,t.t),e.pixelStorei(e.UNPACK_PREMULTIPLY_ALPHA_WEBGL,!0),e.pixelStorei(e.UNPACK_FLIP_Y_WEBGL,!1),e.texImage2D(e.TEXTURE_2D,0,e.RGBA,e.RGBA,e.UNSIGNED_BYTE,r),t.w=r.width||r.naturalWidth,t.h=r.height||r.naturalHeight,a.mips!==!1&&(e.generateMipmap(e.TEXTURE_2D),e.texParameteri(e.TEXTURE_2D,e.TEXTURE_MIN_FILTER,e.LINEAR_MIPMAP_LINEAR)),t}u.texture=(t,r={})=>Q(j(1,1,r),t,r),u.update=(t,r)=>Q(t,r,{mips:!1}),u.load=(t,r={})=>new Promise((a,c)=>{const i=new Image;i.onload=()=>{try{a(u.texture(i,r))}catch(o){c(o)}},i.onerror=()=>{console.error(`[gg_casino] screen: could not load ${t}`),c(new Error(`could not load ${t}`))},i.src=t}),u.loadAll=async(t,r)=>{const a={};return await Promise.all(Object.entries(t).map(async([c,i])=>{a[c]=await u.load(i,r)})),a},u.sub=(t,r,a,c,i)=>({t:t.t,w:c,h:i,flip:t.flip,u0:r/t.w,v0:a/t.h,u1:(r+c)/t.w,v1:(a+i)/t.h,base:t}),u.grid=(t,r,a)=>{const c=[],i=t.w/r,o=t.h/a;for(let n=0;n<a;n++)for(let s=0;s<r;s++)c.push(u.sub(t,s*i,n*o,i,o));return c};const M=new Map;u.text=(t,r,a,c)=>{let i=M.get(t);if(i)return i;const o=document.createElement("canvas");if(o.width=Math.ceil(r),o.height=Math.ceil(a),c(o.getContext("2d"),o.width,o.height),i=u.texture(o),M.set(t,i),M.size>400){const n=M.keys().next().value;e.deleteTexture(M.get(n).t),M.delete(n)}return i};function P(t,r){const a=document.createElement("canvas");return a.width=a.height=t,r(a.getContext("2d"),t),u.texture(a)}u.white=P(4,(t,r)=>{t.fillStyle="#fff",t.fillRect(0,0,r,r)}),u.dot=P(128,(t,r)=>{const a=t.createRadialGradient(r/2,r/2,0,r/2,r/2,r/2);a.addColorStop(0,"rgba(255,255,255,1)"),a.addColorStop(.25,"rgba(255,255,255,0.55)"),a.addColorStop(.6,"rgba(255,255,255,0.12)"),a.addColorStop(1,"rgba(255,255,255,0)"),t.fillStyle=a,t.fillRect(0,0,r,r)}),u.ring=P(256,(t,r)=>{t.strokeStyle="#fff",t.lineWidth=6,t.shadowColor="#fff",t.shadowBlur=10,t.beginPath(),t.arc(r/2,r/2,r/2-16,0,Math.PI*2),t.stroke()}),u.spark=P(128,(t,r)=>{const a=t.createRadialGradient(r/2,r/2,0,r/2,r/2,r/2);a.addColorStop(0,"rgba(255,255,255,1)"),a.addColorStop(.15,"rgba(255,255,255,0.5)"),a.addColorStop(.5,"rgba(255,255,255,0)"),t.fillStyle=a,t.fillRect(0,0,r,r),t.globalCompositeOperation="lighter";for(const c of[0,Math.PI/2]){t.save(),t.translate(r/2,r/2),t.rotate(c);const i=t.createLinearGradient(-r/2,0,r/2,0);i.addColorStop(0,"rgba(255,255,255,0)"),i.addColorStop(.5,"rgba(255,255,255,0.95)"),i.addColorStop(1,"rgba(255,255,255,0)"),t.fillStyle=i,t.fillRect(-r/2,-2,r,4),t.restore()}}),u.soft=P(128,(t,r)=>{const a=q(91);for(let c=0;c<26;c++){const i=r*(.3+a()*.4),o=r*(.3+a()*.4),n=r*(.12+a()*.2),s=t.createRadialGradient(i,o,0,i,o,n);s.addColorStop(0,"rgba(255,255,255,0.16)"),s.addColorStop(1,"rgba(255,255,255,0)"),t.fillStyle=s,t.fillRect(0,0,r,r)}}),u.streak=P(128,(t,r)=>{const a=t.createLinearGradient(0,0,r,0);a.addColorStop(0,"rgba(255,255,255,0)"),a.addColorStop(.7,"rgba(255,255,255,0.7)"),a.addColorStop(1,"rgba(255,255,255,0)");const c=t.createLinearGradient(0,0,0,r);c.addColorStop(0,"rgba(0,0,0,0)"),c.addColorStop(.5,"rgba(0,0,0,1)"),c.addColorStop(1,"rgba(0,0,0,0)"),t.fillStyle=a,t.fillRect(0,r*.4,r,r*.2),t.globalCompositeOperation="destination-in",t.fillStyle=c,t.fillRect(0,0,r,r)});function N(t,r,a){t=Math.max(1,Math.round(t)),r=Math.max(1,Math.round(r));const c=j(t,r);e.bindTexture(e.TEXTURE_2D,c.t),a&&he?e.texImage2D(e.TEXTURE_2D,0,e.RGBA16F,t,r,0,e.RGBA,e.HALF_FLOAT,null):e.texImage2D(e.TEXTURE_2D,0,e.RGBA8,t,r,0,e.RGBA,e.UNSIGNED_BYTE,null),c.flip=!0;const i=e.createFramebuffer();return e.bindFramebuffer(e.FRAMEBUFFER,i),e.framebufferTexture2D(e.FRAMEBUFFER,e.COLOR_ATTACHMENT0,e.TEXTURE_2D,c.t,0),e.bindFramebuffer(e.FRAMEBUFFER,null),{fb:i,tex:c,w:t,h:r,t:c.t,flip:!0,u0:0,v0:0,u1:1,v1:1,isTarget:!0}}u.target=(t,r,a={})=>N(t,r,!!a.hdr);const _=N(l,v,E.hdr!==!1),h=[];for(let t=1,r=l/2,a=v/2;t<=5&&r>=8&&a>=8;t++,r/=2,a/=2)h.push(N(r,a,!0));u.scene=_;let p=_,G="normal",w=!1;const V=K(ie,ce),O=24,J=4096,f=new Float32Array(O*J);let A=0,z=null,X="normal";const Z=e.createVertexArray(),ee=e.createBuffer();e.bindVertexArray(Z),e.bindBuffer(e.ARRAY_BUFFER,ee),e.bufferData(e.ARRAY_BUFFER,f.byteLength,e.DYNAMIC_DRAW);for(let t=0;t<6;t++)e.enableVertexAttribArray(t),e.vertexAttribPointer(t,4,e.FLOAT,!1,O*4,t*16),e.vertexAttribDivisor(t,1);e.bindVertexArray(null);const Te=e.createVertexArray();function te(t){e.enable(e.BLEND),t==="add"?e.blendFunc(e.ONE,e.ONE):t==="screen"?e.blendFunc(e.ONE,e.ONE_MINUS_SRC_COLOR):t==="multiply"?e.blendFuncSeparate(e.DST_COLOR,e.ONE_MINUS_SRC_ALPHA,e.ONE,e.ONE_MINUS_SRC_ALPHA):t==="none"?e.disable(e.BLEND):e.blendFunc(e.ONE,e.ONE_MINUS_SRC_ALPHA)}function F(t){e.bindFramebuffer(e.FRAMEBUFFER,t?t.fb:null);const r=t?t.w:g.width,a=t?t.h:g.height;e.viewport(0,0,r,a)}function y(){A&&(e.useProgram(V.p),e.uniform2f(V.uni.uView.loc,p.w,p.h),e.activeTexture(e.TEXTURE0),e.bindTexture(e.TEXTURE_2D,z),e.uniform1i(V.uni.uTex.loc,0),te(X),e.bindVertexArray(Z),e.bindBuffer(e.ARRAY_BUFFER,ee),e.bufferSubData(e.ARRAY_BUFFER,0,f.subarray(0,A*O)),e.drawArraysInstanced(e.TRIANGLE_STRIP,0,4,A),e.bindVertexArray(null),A=0)}u.flush=y,u.use=t=>{y(),p=t||_,F(p),w&&(e.disable(e.SCISSOR_TEST),w=!1)},u.clear=(t=0,r=0,a=0,c=1)=>{y(),e.disable(e.SCISSOR_TEST),e.clearColor(t*c,r*c,a*c,c),e.clear(e.COLOR_BUFFER_BIT),w&&e.enable(e.SCISSOR_TEST)},u.clip=(t,r,a,c)=>{y(),e.enable(e.SCISSOR_TEST),w=!0,e.scissor(Math.round(t),Math.round(p.h-r-c),Math.round(a),Math.round(c))},u.unclip=()=>{y(),e.disable(e.SCISSOR_TEST),w=!1},u.blend=t=>{G=t||"normal"};const k=[1,1,1];u.sprite=(t,r,a,c,i,o)=>{if(!t)return;o=o||{};const n=o.blend||(o.add?"add":G),s=t.isTarget?t.tex:t;A&&(s.t!==z||n!==X)&&y(),A>=J&&y(),z=s.t,X=n;const T=(t.isTarget,t);let b=T.u0,m=T.v0,C=T.u1,S=T.v1;if(o.crop){const re=C-b,ae=S-m,D=o.crop;[b,m,C,S]=[b+re*D[0],m+ae*D[1],b+re*D[2],m+ae*D[3]]}T.flip&&(m=1-m,S=1-S),o.flipX&&([b,C]=[C,b]),o.flipY&&([m,S]=[S,m]);const B=o.alpha??1,W=o.tint||k,Y=o.shineColor||[1.6,1.5,1.3],x=A*O;f[x]=r,f[x+1]=a,f[x+2]=c,f[x+3]=i,f[x+4]=o.ax??.5,f[x+5]=o.ay??.5,f[x+6]=o.rot||0,f[x+7]=o.shine??-1,f[x+8]=b,f[x+9]=m,f[x+10]=C,f[x+11]=S,f[x+12]=W[0]*B,f[x+13]=W[1]*B,f[x+14]=W[2]*B,f[x+15]=n==="add"?0:B,f[x+16]=o.shineWidth??.12,f[x+17]=o.glow||0,f[x+18]=o.sx||0,f[x+19]=o.sy||0,f[x+20]=Y[0],f[x+21]=Y[1],f[x+22]=Y[2],f[x+23]=0,A++},u.rect=(t,r,a,c,i,o={})=>{const n=i||[1,1,1,1],s=(n[3]??1)*(o.alpha??1);u.sprite(u.white,t,r,a,c,{...o,ax:o.ax??0,ay:o.ay??0,tint:[n[0],n[1],n[2]],alpha:s})},u.shader=t=>K(le,ue+t);const me=u.shader(se),be=u.shader(fe),Ee=u.shader(ve),ge=u.shader(xe),ye=u.shader(de);function Se(t,r,a){for(const c in r){const i=t.uni[c];if(!i)continue;const o=r[c];if(o&&typeof o=="object"&&o.t){const n=a.n++;e.activeTexture(e.TEXTURE0+n),e.bindTexture(e.TEXTURE_2D,o.isTarget?o.tex.t:o.t),e.uniform1i(i.loc,n)}else typeof o=="number"?i.type===e.INT||i.type===e.BOOL?e.uniform1i(i.loc,o):e.uniform1f(i.loc,o):typeof o=="boolean"?e.uniform1i(i.loc,o?1:0):(Array.isArray(o)||o instanceof Float32Array)&&(o.length===2?e.uniform2fv(i.loc,o):o.length===3?e.uniform3fv(i.loc,o):o.length===4?e.uniform4fv(i.loc,o):i.type===e.FLOAT?e.uniform1fv(i.loc,o):i.type===e.FLOAT_VEC2?e.uniform2fv(i.loc,o):i.type===e.FLOAT_VEC3?e.uniform3fv(i.loc,o):i.type===e.FLOAT_VEC4&&e.uniform4fv(i.loc,o))}}function I(t,r,a={}){y();const c=a.rect||[0,0,p.w,p.h];e.useProgram(t.p),t.uni.uRect&&e.uniform4f(t.uni.uRect.loc,c[0],c[1],c[2],c[3]),t.uni.uView&&e.uniform2f(t.uni.uView.loc,p.w,p.h),t.uni.uTime&&e.uniform1f(t.uni.uTime.loc,u.now/1e3),t.uni.uRes&&e.uniform2f(t.uni.uRes.loc,c[2],c[3]),Se(t,r||{},{n:0}),te(a.blend||"normal"),e.bindVertexArray(Te),e.drawArrays(e.TRIANGLE_STRIP,0,4)}u.pass=(t,r,a)=>I(t,r,a),u.cylinder=(t,r,a,c,i,o={})=>{const n=(t.isTarget,t);let s=n.v0,T=n.v1;n.flip&&(s=1-s,T=1-T),I(ye,{uTex0:n,uSpan:o.span??1.6,uShade:o.shade??.75,uBlur:o.blur||0,uSpec:o.spec??.35,uScroll:o.scroll||0,uCrop:[n.u0,s,n.u1,T]},{rect:[r,a,c,i],blend:o.blend||"normal"})};const d=t=>Array.isArray(t)?Array.isArray(t[0])?t[Math.random()*t.length|0]:t.length===2&&typeof t[0]=="number"?t[0]+Math.random()*(t[1]-t[0]):t:t;u.particles=(t=512,r={})=>{const a=[];return{get count(){return a.length},clear(){a.length=0},emit(i,o){for(let n=0;n<i&&a.length<t;n++){const s=typeof o=="function"?o(n):o,T=d(s.tint)||[1,1,1],b=s.tint1?d(s.tint1):T;a.push({x:d(s.x)||0,y:d(s.y)||0,vx:d(s.vx)||0,vy:d(s.vy)||0,ax:d(s.ax)||0,ay:d(s.ay)||0,drag:d(s.drag)||0,life:d(s.life)||1,age:0,size:d(s.size)??8,size1:s.size1!==void 0?d(s.size1):void 0,rot:d(s.rot)||0,vr:d(s.vr)||0,alpha:d(s.alpha)??1,alpha1:s.alpha1!==void 0?d(s.alpha1):0,tint:T,tint1:b,tex:s.tex||r.tex||u.dot,stretch:d(s.stretch)||0,blend:s.blend||r.blend||"add",aspect:d(s.aspect)||1,fadeIn:d(s.fadeIn)||.08})}},step(i){for(let o=a.length-1;o>=0;o--){const n=a[o];if(n.age+=i,n.age>=n.life){a[o]=a[a.length-1],a.pop();continue}const s=n.drag?Math.exp(-n.drag*i):1;n.vx=(n.vx+n.ax*i)*s,n.vy=(n.vy+n.ay*i)*s,n.x+=n.vx*i,n.y+=n.vy*i,n.rot+=n.vr*i}},draw(i={}){const o=i.tint||k;for(const n of a){const s=n.age/n.life,T=Math.min(1,n.age/Math.max(.001,n.fadeIn*n.life)),b=U(n.alpha,n.alpha1,s)*T*(i.alpha??1);if(b<=.002)continue;const m=n.size1!==void 0?U(n.size,n.size1,s):n.size,C=[U(n.tint[0],n.tint1[0],s)*o[0],U(n.tint[1],n.tint1[1],s)*o[1],U(n.tint[2],n.tint1[2],s)*o[2]];if(n.stretch){const S=Math.hypot(n.vx,n.vy);u.sprite(n.tex,n.x,n.y,m+S*n.stretch,m*.35,{rot:Math.atan2(n.vy,n.vx),tint:C,alpha:b,blend:n.blend})}else u.sprite(n.tex,n.x,n.y,m*n.aspect,m,{rot:n.rot,tint:C,alpha:b,blend:n.blend})}}}};let H=0;return u.frame=t=>{u.now=t,u.dt=H?Math.min(.1,Math.max(0,(t-H)/1e3)):1/30,H=t,u.use(_),u.clear(L[0],L[1],L[2],L[3]??1),G="normal"},u.finish=(t={})=>{y(),w&&(e.disable(e.SCISSOR_TEST),w=!1);const r=t.bloom===!1?null:{threshold:1,knee:.5,strength:.6,radius:1,...t.bloom||{}};let a=null;if(r&&h.length){p=h[0],F(p),I(me,{uTex0:_,uThreshold:r.threshold,uKnee:Math.max(.01,r.knee)},{blend:"none"});for(let i=1;i<h.length;i++)p=h[i],F(p),I(be,{uTex0:h[i-1],uTexel:[1/h[i-1].w,1/h[i-1].h]},{blend:"none"});for(let i=h.length-2;i>=0;i--)p=h[i],F(p),I(Ee,{uTex0:h[i+1],uTexel:[1/h[i+1].w,1/h[i+1].h],uRadius:r.radius},{blend:"add"});a=h[0]}p={w:g.width,h:g.height,fb:null},F(null);const c=t.tintGrade||k;I(ge,{uTex0:_,uTex1:a||_,uHasBloom:a?1:0,uBloom:r?r.strength:0,uExposure:t.exposure??1,uTonemap:t.tonemap?1:0,uSat:t.saturation??1,uContrast:t.contrast??1,uVignette:t.vignette||0,uAberr:t.aberration||0,uGrain:t.grain||0,uGrade:[c[0],c[1],c[2]]},{blend:"none"}),p=_},u}oe.gl={create:pe,ease:ne,lerp:U,clamp:R,rand:q}})();
