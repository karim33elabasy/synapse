(function dartProgram(){function copyProperties(a,b){var s=Object.keys(a)
for(var r=0;r<s.length;r++){var q=s[r]
b[q]=a[q]}}function mixinPropertiesHard(a,b){var s=Object.keys(a)
for(var r=0;r<s.length;r++){var q=s[r]
if(!b.hasOwnProperty(q)){b[q]=a[q]}}}function mixinPropertiesEasy(a,b){Object.assign(b,a)}var z=function(){var s=function(){}
s.prototype={p:{}}
var r=new s()
if(!(Object.getPrototypeOf(r)&&Object.getPrototypeOf(r).p===s.prototype.p))return false
try{if(typeof navigator!="undefined"&&typeof navigator.userAgent=="string"&&navigator.userAgent.indexOf("Chrome/")>=0)return true
if(typeof version=="function"&&version.length==0){var q=version()
if(/^\d+\.\d+\.\d+\.\d+$/.test(q))return true}}catch(p){}return false}()
function inherit(a,b){a.prototype.constructor=a
a.prototype["$i"+a.name]=a
if(b!=null){if(z){Object.setPrototypeOf(a.prototype,b.prototype)
return}var s=Object.create(b.prototype)
copyProperties(a.prototype,s)
a.prototype=s}}function inheritMany(a,b){for(var s=0;s<b.length;s++){inherit(b[s],a)}}function mixinEasy(a,b){mixinPropertiesEasy(b.prototype,a.prototype)
a.prototype.constructor=a}function mixinHard(a,b){mixinPropertiesHard(b.prototype,a.prototype)
a.prototype.constructor=a}function lazy(a,b,c,d){var s=a
a[b]=s
a[c]=function(){if(a[b]===s){a[b]=d()}a[c]=function(){return this[b]}
return a[b]}}function lazyFinal(a,b,c,d){var s=a
a[b]=s
a[c]=function(){if(a[b]===s){var r=d()
if(a[b]!==s){A.Ed(b)}a[b]=r}var q=a[b]
a[c]=function(){return q}
return q}}function makeConstList(a,b){if(b!=null)A.u(a,b)
a.$flags=7
return a}function convertToFastObject(a){function t(){}t.prototype=a
new t()
return a}function convertAllToFastObject(a){for(var s=0;s<a.length;++s){convertToFastObject(a[s])}}var y=0
function instanceTearOffGetter(a,b){var s=null
return a?function(c){if(s===null)s=A.vI(b)
return new s(c,this)}:function(){if(s===null)s=A.vI(b)
return new s(this,null)}}function staticTearOffGetter(a){var s=null
return function(){if(s===null)s=A.vI(a).prototype
return s}}var x=0
function tearOffParameters(a,b,c,d,e,f,g,h,i,j){if(typeof h=="number"){h+=x}return{co:a,iS:b,iI:c,rC:d,dV:e,cs:f,fs:g,fT:h,aI:i||0,nDA:j}}function installStaticTearOff(a,b,c,d,e,f,g,h){var s=tearOffParameters(a,true,false,c,d,e,f,g,h,false)
var r=staticTearOffGetter(s)
a[b]=r}function installInstanceTearOff(a,b,c,d,e,f,g,h,i,j){c=!!c
var s=tearOffParameters(a,false,c,d,e,f,g,h,i,!!j)
var r=instanceTearOffGetter(c,s)
a[b]=r}function setOrUpdateInterceptorsByTag(a){var s=v.interceptorsByTag
if(!s){v.interceptorsByTag=a
return}copyProperties(a,s)}function setOrUpdateLeafTags(a){var s=v.leafTags
if(!s){v.leafTags=a
return}copyProperties(a,s)}function updateTypes(a){var s=v.types
var r=s.length
s.push.apply(s,a)
return r}function updateHolder(a,b){copyProperties(b,a)
return a}var hunkHelpers=function(){var s=function(a,b,c,d,e){return function(f,g,h,i){return installInstanceTearOff(f,g,a,b,c,d,[h],i,e,false)}},r=function(a,b,c,d){return function(e,f,g,h){return installStaticTearOff(e,f,a,b,c,[g],h,d)}}
return{inherit:inherit,inheritMany:inheritMany,mixin:mixinEasy,mixinHard:mixinHard,installStaticTearOff:installStaticTearOff,installInstanceTearOff:installInstanceTearOff,_instance_0u:s(0,0,null,["$0"],0),_instance_1u:s(0,1,null,["$1"],0),_instance_2u:s(0,2,null,["$2"],0),_instance_0i:s(1,0,null,["$0"],0),_instance_1i:s(1,1,null,["$1"],0),_instance_2i:s(1,2,null,["$2"],0),_static_0:r(0,null,["$0"],0),_static_1:r(1,null,["$1"],0),_static_2:r(2,null,["$2"],0),makeConstList:makeConstList,lazy:lazy,lazyFinal:lazyFinal,updateHolder:updateHolder,convertToFastObject:convertToFastObject,updateTypes:updateTypes,setOrUpdateInterceptorsByTag:setOrUpdateInterceptorsByTag,setOrUpdateLeafTags:setOrUpdateLeafTags}}()
function initializeDeferredHunk(a){x=v.types.length
a(hunkHelpers,v,w,$)}var J={
vR(a,b,c,d){return{i:a,p:b,e:c,x:d}},
uc(a){var s,r,q,p,o,n="_$dart_js",m=a[v.dispatchPropertyName]
if(m==null)if($.vP==null){A.DK()
m=a[v.dispatchPropertyName]}if(m!=null){s=m.p
if(!1===s)return m.i
if(!0===s)return a
r=Object.getPrototypeOf(a)
if(s===r)return m.i
if(m.e===r)throw A.b(A.vb("Return interceptor for "+A.q(s(a,m))))}q=a.constructor
if(q==null)p=null
else{o=$.rI
if(o==null)o=$.rI=A.ub(n)
p=q[o]}if(p!=null)return p
p=A.DU(a)
if(p!=null)return p
if(typeof a=="function")return B.bj
s=Object.getPrototypeOf(a)
if(s==null)return B.ag
if(s===Object.prototype)return B.ag
if(typeof q=="function"){o=$.rI
if(o==null)o=$.rI=A.ub(n)
Object.defineProperty(q,o,{value:B.a_,enumerable:false,writable:true,configurable:true})
return B.a_}return B.a_},
uW(a,b){if(a<0||a>4294967295)throw A.b(A.ab(a,0,4294967295,"length",null))
return J.A6(new Array(a),b)},
uX(a,b){if(a<0)throw A.b(A.H("Length must be a non-negative integer: "+a,null))
return A.u(new Array(a),b.h("w<0>"))},
A6(a,b){var s=A.u(a,b.h("w<0>"))
s.$flags=1
return s},
A7(a,b){return J.w0(a,b)},
dB(a){if(typeof a=="number"){if(Math.floor(a)==a)return J.fk.prototype
return J.iu.prototype}if(typeof a=="string")return J.cm.prototype
if(a==null)return J.dR.prototype
if(typeof a=="boolean")return J.it.prototype
if(Array.isArray(a))return J.w.prototype
if(typeof a!="object"){if(typeof a=="function")return J.aX.prototype
if(typeof a=="symbol")return J.cX.prototype
if(typeof a=="bigint")return J.aM.prototype
return a}if(a instanceof A.k)return a
return J.uc(a)},
aa(a){if(typeof a=="string")return J.cm.prototype
if(a==null)return a
if(Array.isArray(a))return J.w.prototype
if(typeof a!="object"){if(typeof a=="function")return J.aX.prototype
if(typeof a=="symbol")return J.cX.prototype
if(typeof a=="bigint")return J.aM.prototype
return a}if(a instanceof A.k)return a
return J.uc(a)},
bk(a){if(a==null)return a
if(Array.isArray(a))return J.w.prototype
if(typeof a!="object"){if(typeof a=="function")return J.aX.prototype
if(typeof a=="symbol")return J.cX.prototype
if(typeof a=="bigint")return J.aM.prototype
return a}if(a instanceof A.k)return a
return J.uc(a)},
DE(a){if(typeof a=="number")return J.dS.prototype
if(typeof a=="string")return J.cm.prototype
if(a==null)return a
if(!(a instanceof A.k))return J.dd.prototype
return a},
vN(a){if(typeof a=="string")return J.cm.prototype
if(a==null)return a
if(!(a instanceof A.k))return J.dd.prototype
return a},
ua(a){if(a==null)return a
if(typeof a!="object"){if(typeof a=="function")return J.aX.prototype
if(typeof a=="symbol")return J.cX.prototype
if(typeof a=="bigint")return J.aM.prototype
return a}if(a instanceof A.k)return a
return J.uc(a)},
z(a,b){if(a==null)return b==null
if(typeof a!="object")return b!=null&&a===b
return J.dB(a).D(a,b)},
eU(a,b){if(typeof b==="number")if(Array.isArray(a)||typeof a=="string"||A.yo(a,a[v.dispatchPropertyName]))if(b>>>0===b&&b<a.length)return a[b]
return J.aa(a).i(a,b)},
kP(a,b,c){if(typeof b==="number")if((Array.isArray(a)||A.yo(a,a[v.dispatchPropertyName]))&&!(a.$flags&2)&&b>>>0===b&&b<a.length)return a[b]=c
return J.bk(a).m(a,b,c)},
hK(a,b){return J.bk(a).q(a,b)},
zf(a,b){return J.bk(a).a7(a,b)},
zg(a,b){return J.vN(a).e1(a,b)},
zh(a){return J.ua(a).iC(a)},
cL(a,b,c){return J.ua(a).e2(a,b,c)},
zi(a,b){return J.bk(a).e5(a,b)},
w0(a,b){return J.DE(a).a_(a,b)},
w1(a,b){return J.aa(a).W(a,b)},
kQ(a,b){return J.bk(a).X(a,b)},
zj(a){return J.ua(a).gau(a)},
U(a){return J.dB(a).gv(a)},
kR(a){return J.aa(a).gE(a)},
zk(a){return J.aa(a).gaO(a)},
a0(a){return J.bk(a).gA(a)},
aL(a){return J.aa(a).gk(a)},
zl(a){return J.ua(a).gjb(a)},
w2(a){return J.dB(a).ga4(a)},
dE(a,b,c){return J.bk(a).b9(a,b,c)},
zm(a,b,c){return J.vN(a).cB(a,b,c)},
zn(a,b){return J.aa(a).sk(a,b)},
zo(a,b,c,d,e){return J.bk(a).R(a,b,c,d,e)},
kS(a,b){return J.bk(a).aT(a,b)},
w3(a,b){return J.bk(a).cL(a,b)},
zp(a,b){return J.vN(a).dE(a,b)},
w4(a,b){return J.bk(a).bO(a,b)},
zq(a){return J.bk(a).jt(a)},
bb(a){return J.dB(a).j(a)},
W:function W(){},
it:function it(){},
dR:function dR(){},
ag:function ag(){},
cn:function cn(){},
iS:function iS(){},
dd:function dd(){},
aX:function aX(){},
aM:function aM(){},
cX:function cX(){},
w:function w(a){this.$ti=a},
is:function is(){},
no:function no(a){this.$ti=a},
dF:function dF(a,b,c){var _=this
_.a=a
_.b=b
_.c=0
_.d=null
_.$ti=c},
dS:function dS(){},
fk:function fk(){},
iu:function iu(){},
cm:function cm(){}},A={v_:function v_(){},
AQ(a){var s,r=a.a
if(!B.a.K(r,"_"))return r
s=B.a.c7(r,"@")
if(s===-1)return r
return B.a.t(r,0,s)},
i1(a,b,c){if(t.O.b(a))return new A.h5(a,b.h("@<0>").I(c).h("h5<1,2>"))
return new A.cO(a,b.h("@<0>").I(c).h("cO<1,2>"))},
wt(a){return new A.cZ("Field '"+a+"' has been assigned during initialization.")},
wu(a){return new A.cZ("Field '"+a+"' has not been initialized.")},
Ab(a){return new A.cZ("Field '"+a+"' has already been initialized.")},
uf(a){var s,r=a^48
if(r<=9)return r
s=a|32
if(97<=s&&s<=102)return s-87
return-1},
au(a,b){a=a+b&536870911
a=a+((a&524287)<<10)&536870911
return a^a>>>6},
fL(a){a=a+((a&67108863)<<3)&536870911
a^=a>>>11
return a+((a&16383)<<15)&536870911},
wX(a,b,c){return A.fL(A.au(A.au(c,a),b))},
bz(a,b,c){return a},
vQ(a){var s,r
for(s=$.dx.length,r=0;r<s;++r)if(a===$.dx[r])return!0
return!1},
bI(a,b,c,d){A.aH(b,"start")
if(c!=null){A.aH(c,"end")
if(b>c)A.r(A.ab(b,0,c,"start",null))}return new A.da(a,b,c,d.h("da<0>"))},
nA(a,b,c,d){if(t.O.b(a))return new A.bT(a,b,c.h("@<0>").I(d).h("bT<1,2>"))
return new A.bX(a,b,c.h("@<0>").I(d).h("bX<1,2>"))},
wY(a,b,c){var s="takeCount"
A.hN(b,s)
A.aH(b,s)
if(t.O.b(a))return new A.f9(a,b,c.h("f9<0>"))
return new A.dc(a,b,c.h("dc<0>"))},
wR(a,b,c){var s="count"
if(t.O.b(a)){A.hN(b,s)
A.aH(b,s)
return new A.dM(a,b,c.h("dM<0>"))}A.hN(b,s)
A.aH(b,s)
return new A.c0(a,b,c.h("c0<0>"))},
bV(){return new A.aU("No element")},
wp(){return new A.aU("Too few elements")},
j4(a,b,c,d){if(c-b<=32)A.AK(a,b,c,d)
else A.AJ(a,b,c,d)},
AK(a,b,c,d){var s,r,q,p,o
for(s=b+1,r=J.aa(a);s<=c;++s){q=r.i(a,s)
p=s
for(;;){if(!(p>b&&d.$2(r.i(a,p-1),q)>0))break
o=p-1
r.m(a,p,r.i(a,o))
p=o}r.m(a,p,q)}},
AJ(a3,a4,a5,a6){var s,r,q,p,o,n,m,l,k,j,i=B.b.U(a5-a4+1,6),h=a4+i,g=a5-i,f=B.b.U(a4+a5,2),e=f-i,d=f+i,c=J.aa(a3),b=c.i(a3,h),a=c.i(a3,e),a0=c.i(a3,f),a1=c.i(a3,d),a2=c.i(a3,g)
if(a6.$2(b,a)>0){s=a
a=b
b=s}if(a6.$2(a1,a2)>0){s=a2
a2=a1
a1=s}if(a6.$2(b,a0)>0){s=a0
a0=b
b=s}if(a6.$2(a,a0)>0){s=a0
a0=a
a=s}if(a6.$2(b,a1)>0){s=a1
a1=b
b=s}if(a6.$2(a0,a1)>0){s=a1
a1=a0
a0=s}if(a6.$2(a,a2)>0){s=a2
a2=a
a=s}if(a6.$2(a,a0)>0){s=a0
a0=a
a=s}if(a6.$2(a1,a2)>0){s=a2
a2=a1
a1=s}c.m(a3,h,b)
c.m(a3,f,a0)
c.m(a3,g,a2)
c.m(a3,e,c.i(a3,a4))
c.m(a3,d,c.i(a3,a5))
r=a4+1
q=a5-1
p=J.z(a6.$2(a,a1),0)
if(p)for(o=r;o<=q;++o){n=c.i(a3,o)
m=a6.$2(n,a)
if(m===0)continue
if(m<0){if(o!==r){c.m(a3,o,c.i(a3,r))
c.m(a3,r,n)}++r}else for(;;){m=a6.$2(c.i(a3,q),a)
if(m>0){--q
continue}else{l=q-1
if(m<0){c.m(a3,o,c.i(a3,r))
k=r+1
c.m(a3,r,c.i(a3,q))
c.m(a3,q,n)
q=l
r=k
break}else{c.m(a3,o,c.i(a3,q))
c.m(a3,q,n)
q=l
break}}}}else for(o=r;o<=q;++o){n=c.i(a3,o)
if(a6.$2(n,a)<0){if(o!==r){c.m(a3,o,c.i(a3,r))
c.m(a3,r,n)}++r}else if(a6.$2(n,a1)>0)for(;;)if(a6.$2(c.i(a3,q),a1)>0){--q
if(q<o)break
continue}else{l=q-1
if(a6.$2(c.i(a3,q),a)<0){c.m(a3,o,c.i(a3,r))
k=r+1
c.m(a3,r,c.i(a3,q))
c.m(a3,q,n)
r=k}else{c.m(a3,o,c.i(a3,q))
c.m(a3,q,n)}q=l
break}}j=r-1
c.m(a3,a4,c.i(a3,j))
c.m(a3,j,a)
j=q+1
c.m(a3,a5,c.i(a3,j))
c.m(a3,j,a1)
A.j4(a3,a4,r-2,a6)
A.j4(a3,q+2,a5,a6)
if(p)return
if(r<h&&q>g){while(J.z(a6.$2(c.i(a3,r),a),0))++r
while(J.z(a6.$2(c.i(a3,q),a1),0))--q
for(o=r;o<=q;++o){n=c.i(a3,o)
if(a6.$2(n,a)===0){if(o!==r){c.m(a3,o,c.i(a3,r))
c.m(a3,r,n)}++r}else if(a6.$2(n,a1)===0)for(;;)if(a6.$2(c.i(a3,q),a1)===0){--q
if(q<o)break
continue}else{l=q-1
if(a6.$2(c.i(a3,q),a)<0){c.m(a3,o,c.i(a3,r))
k=r+1
c.m(a3,r,c.i(a3,q))
c.m(a3,q,n)
r=k}else{c.m(a3,o,c.i(a3,q))
c.m(a3,q,n)}q=l
break}}A.j4(a3,r,q,a6)}else A.j4(a3,r,q,a6)},
cQ:function cQ(a,b){this.a=a
this.$ti=b},
dG:function dG(a,b,c){var _=this
_.a=a
_.b=b
_.d=_.c=null
_.$ti=c},
cz:function cz(){},
i2:function i2(a,b){this.a=a
this.$ti=b},
cO:function cO(a,b){this.a=a
this.$ti=b},
h5:function h5(a,b){this.a=a
this.$ti=b},
h_:function h_(){},
qI:function qI(a,b){this.a=a
this.b=b},
ae:function ae(a,b){this.a=a
this.$ti=b},
cP:function cP(a,b){this.a=a
this.$ti=b},
lv:function lv(a,b){this.a=a
this.b=b},
lu:function lu(a){this.a=a},
cZ:function cZ(a){this.a=a},
bn:function bn(a){this.a=a},
uw:function uw(){},
od:function od(){},
x:function x(){},
X:function X(){},
da:function da(a,b,c,d){var _=this
_.a=a
_.b=b
_.c=c
_.$ti=d},
as:function as(a,b,c){var _=this
_.a=a
_.b=b
_.c=0
_.d=null
_.$ti=c},
bX:function bX(a,b,c){this.a=a
this.b=b
this.$ti=c},
bT:function bT(a,b,c){this.a=a
this.b=b
this.$ti=c},
cp:function cp(a,b,c){var _=this
_.a=null
_.b=a
_.c=b
_.$ti=c},
a8:function a8(a,b,c){this.a=a
this.b=b
this.$ti=c},
c6:function c6(a,b,c){this.a=a
this.b=b
this.$ti=c},
eg:function eg(a,b){this.a=a
this.b=b},
fb:function fb(a,b,c){this.a=a
this.b=b
this.$ti=c},
ih:function ih(a,b,c,d){var _=this
_.a=a
_.b=b
_.c=c
_.d=null
_.$ti=d},
dc:function dc(a,b,c){this.a=a
this.b=b
this.$ti=c},
f9:function f9(a,b,c){this.a=a
this.b=b
this.$ti=c},
ji:function ji(a,b,c){this.a=a
this.b=b
this.$ti=c},
c0:function c0(a,b,c){this.a=a
this.b=b
this.$ti=c},
dM:function dM(a,b,c){this.a=a
this.b=b
this.$ti=c},
j3:function j3(a,b){this.a=a
this.b=b},
cV:function cV(a){this.$ti=a},
ic:function ic(){},
fU:function fU(a,b){this.a=a
this.$ti=b},
jx:function jx(a,b){this.a=a
this.$ti=b},
fy:function fy(a,b){this.a=a
this.$ti=b},
iM:function iM(a){this.a=a
this.b=null},
fe:function fe(){},
jn:function jn(){},
eb:function eb(){},
d7:function d7(a,b){this.a=a
this.$ti=b},
fJ:function fJ(a){this.a=a},
hC:function hC(){},
zH(){throw A.b(A.Q("Cannot modify constant Set"))},
yD(a){var s=A.yC(a)
if(s!=null)return s
return"minified:"+a},
yo(a,b){var s
if(b!=null){s=b.x
if(s!=null)return s}return t.dX.b(a)},
q(a){var s
if(typeof a=="string")return a
if(typeof a=="number"){if(a!==0)return""+a}else if(!0===a)return"true"
else if(!1===a)return"false"
else if(a==null)return"null"
s=J.bb(a)
return s},
e_(a){var s,r=$.wD
if(r==null)r=$.wD=Symbol("identityHashCode")
s=a[r]
if(s==null){s=Math.random()*0x3fffffff|0
a[r]=s}return s},
v4(a,b){var s,r=/^\s*[+-]?((0x[a-f0-9]+)|(\d+)|([a-z0-9]+))\s*$/i.exec(a)
if(r==null)return null
s=r[3]
if(s!=null)return parseInt(a,10)
if(r[2]!=null)return parseInt(a,16)
return null},
iU(a){var s,r,q,p
if(a instanceof A.k)return A.b8(A.ba(a),null)
s=J.dB(a)
if(s===B.bi||s===B.bk||t.cx.b(a)){r=B.a2(a)
if(r!=="Object"&&r!=="")return r
q=a.constructor
if(typeof q=="function"){p=q.name
if(typeof p=="string"&&p!=="Object"&&p!=="")return p}}return A.b8(A.ba(a),null)},
wK(a){var s,r,q
if(a==null||typeof a=="number"||A.kC(a))return J.bb(a)
if(typeof a=="string")return JSON.stringify(a)
if(a instanceof A.cR)return a.j(0)
if(a instanceof A.hj)return a.iq(!0)
s=$.z9()
for(r=0;r<1;++r){q=s[r].oD(a)
if(q!=null)return q}return"Instance of '"+A.iU(a)+"'"},
Aq(){if(!!self.location)return self.location.href
return null},
wC(a){var s,r,q,p,o=a.length
if(o<=500)return String.fromCharCode.apply(null,a)
for(s="",r=0;r<o;r=q){q=r+500
p=q<o?q:o
s+=String.fromCharCode.apply(null,a.slice(r,p))}return s},
Au(a){var s,r,q,p=A.u([],t.t)
for(s=a.length,r=0;r<a.length;a.length===s||(0,A.a6)(a),++r){q=a[r]
if(!A.hD(q))throw A.b(A.dy(q))
if(q<=65535)p.push(q)
else if(q<=1114111){p.push(55296+(B.b.a2(q-65536,10)&1023))
p.push(56320+(q&1023))}else throw A.b(A.dy(q))}return A.wC(p)},
wL(a){var s,r,q
for(s=a.length,r=0;r<s;++r){q=a[r]
if(!A.hD(q))throw A.b(A.dy(q))
if(q<0)throw A.b(A.dy(q))
if(q>65535)return A.Au(a)}return A.wC(a)},
Av(a,b,c){var s,r,q,p
if(c<=500&&b===0&&c===a.length)return String.fromCharCode.apply(null,a)
for(s=b,r="";s<c;s=q){q=s+500
p=q<c?q:c
r+=String.fromCharCode.apply(null,a.subarray(s,p))}return r},
aQ(a){var s
if(0<=a){if(a<=65535)return String.fromCharCode(a)
if(a<=1114111){s=a-65536
return String.fromCharCode((B.b.a2(s,10)|55296)>>>0,s&1023|56320)}}throw A.b(A.ab(a,0,1114111,null,null))},
d4(a){if(a.date===void 0)a.date=new Date(a.a)
return a.date},
wJ(a){var s=A.d4(a).getFullYear()+0
return s},
wH(a){var s=A.d4(a).getMonth()+1
return s},
wE(a){var s=A.d4(a).getDate()+0
return s},
wF(a){var s=A.d4(a).getHours()+0
return s},
wG(a){var s=A.d4(a).getMinutes()+0
return s},
wI(a){var s=A.d4(a).getSeconds()+0
return s},
As(a){var s=A.d4(a).getMilliseconds()+0
return s},
At(a){var s=A.d4(a).getDay()+0
return B.b.aS(s+6,7)+1},
Ar(a){var s=a.$thrownJsError
if(s==null)return null
return A.M(s)},
iV(a,b){var s
if(a.$thrownJsError==null){s=new Error()
A.al(a,s)
a.$thrownJsError=s
s.stack=b.j(0)}},
kH(a,b){var s,r="index"
if(!A.hD(b))return new A.a1(!0,b,r,null)
s=J.aL(a)
if(b<0||b>=s)return A.ip(b,s,a,null,r)
return A.nW(b,r)},
Dx(a,b,c){if(a<0||a>c)return A.ab(a,0,c,"start",null)
if(b!=null)if(b<a||b>c)return A.ab(b,a,c,"end",null)
return new A.a1(!0,b,"end",null)},
dy(a){return new A.a1(!0,a,null,null)},
b(a){return A.al(a,new Error())},
al(a,b){var s
if(a==null)a=new A.c3()
b.dartException=a
s=A.Ee
if("defineProperty" in Object){Object.defineProperty(b,"message",{get:s})
b.name=""}else b.toString=s
return b},
Ee(){return J.bb(this.dartException)},
r(a,b){throw A.al(a,b==null?new Error():b)},
A(a,b,c){var s
if(b==null)b=0
if(c==null)c=0
s=Error()
A.r(A.Cs(a,b,c),s)},
Cs(a,b,c){var s,r,q,p,o,n,m,l,k
if(typeof b=="string")s=b
else{r="[]=;add;removeWhere;retainWhere;removeRange;setRange;setInt8;setInt16;setInt32;setUint8;setUint16;setUint32;setFloat32;setFloat64".split(";")
q=r.length
p=b
if(p>q){c=p/q|0
p%=q}s=r[p]}o=typeof c=="string"?c:"modify;remove from;add to".split(";")[c]
n=t.j.b(a)?"list":"ByteData"
m=a.$flags|0
l="a "
if((m&4)!==0)k="constant "
else if((m&2)!==0){k="unmodifiable "
l="an "}else k=(m&1)!==0?"fixed-length ":""
return new A.fO("'"+s+"': Cannot "+o+" "+l+k+n)},
a6(a){throw A.b(A.am(a))},
c4(a){var s,r,q,p,o,n
a=A.yu(a.replace(String({}),"$receiver$"))
s=a.match(/\\\$[a-zA-Z]+\\\$/g)
if(s==null)s=A.u([],t.s)
r=s.indexOf("\\$arguments\\$")
q=s.indexOf("\\$argumentsExpr\\$")
p=s.indexOf("\\$expr\\$")
o=s.indexOf("\\$method\\$")
n=s.indexOf("\\$receiver\\$")
return new A.pg(a.replace(new RegExp("\\\\\\$arguments\\\\\\$","g"),"((?:x|[^x])*)").replace(new RegExp("\\\\\\$argumentsExpr\\\\\\$","g"),"((?:x|[^x])*)").replace(new RegExp("\\\\\\$expr\\\\\\$","g"),"((?:x|[^x])*)").replace(new RegExp("\\\\\\$method\\\\\\$","g"),"((?:x|[^x])*)").replace(new RegExp("\\\\\\$receiver\\\\\\$","g"),"((?:x|[^x])*)"),r,q,p,o,n)},
ph(a){return function($expr$){var $argumentsExpr$="$arguments$"
try{$expr$.$method$($argumentsExpr$)}catch(s){return s.message}}(a)},
x1(a){return function($expr$){try{$expr$.$method$}catch(s){return s.message}}(a)},
v0(a,b){var s=b==null,r=s?null:b.method
return new A.iv(a,r,s?null:b.receiver)},
E(a){if(a==null)return new A.iO(a)
if(a instanceof A.fa)return A.cI(a,a.a)
if(typeof a!=="object")return a
if("dartException" in a)return A.cI(a,a.dartException)
return A.Dg(a)},
cI(a,b){if(t.C.b(b))if(b.$thrownJsError==null)b.$thrownJsError=a
return b},
Dg(a){var s,r,q,p,o,n,m,l,k,j,i,h,g
if(!("message" in a))return a
s=a.message
if("number" in a&&typeof a.number=="number"){r=a.number
q=r&65535
if((B.b.a2(r,16)&8191)===10)switch(q){case 438:return A.cI(a,A.v0(A.q(s)+" (Error "+q+")",null))
case 445:case 5007:A.q(s)
return A.cI(a,new A.fz())}}if(a instanceof TypeError){p=$.yK()
o=$.yL()
n=$.yM()
m=$.yN()
l=$.yQ()
k=$.yR()
j=$.yP()
$.yO()
i=$.yT()
h=$.yS()
g=p.ba(s)
if(g!=null)return A.cI(a,A.v0(s,g))
else{g=o.ba(s)
if(g!=null){g.method="call"
return A.cI(a,A.v0(s,g))}else if(n.ba(s)!=null||m.ba(s)!=null||l.ba(s)!=null||k.ba(s)!=null||j.ba(s)!=null||m.ba(s)!=null||i.ba(s)!=null||h.ba(s)!=null)return A.cI(a,new A.fz())}return A.cI(a,new A.jm(typeof s=="string"?s:""))}if(a instanceof RangeError){if(typeof s=="string"&&s.indexOf("call stack")!==-1)return new A.fF()
s=function(b){try{return String(b)}catch(f){}return null}(a)
return A.cI(a,new A.a1(!1,null,null,typeof s=="string"?s.replace(/^RangeError:\s*/,""):s))}if(typeof InternalError=="function"&&a instanceof InternalError)if(typeof s=="string"&&s==="too much recursion")return new A.fF()
return a},
M(a){var s
if(a instanceof A.fa)return a.b
if(a==null)return new A.hq(a)
s=a.$cachedTrace
if(s!=null)return s
s=new A.hq(a)
if(typeof a==="object")a.$cachedTrace=s
return s},
kI(a){if(a==null)return J.U(a)
if(typeof a=="object")return A.e_(a)
return J.U(a)},
DC(a,b){var s,r,q,p=a.length
for(s=0;s<p;s=q){r=s+1
q=r+1
b.m(0,a[s],a[r])}return b},
CD(a,b,c,d,e,f){switch(b){case 0:return a.$0()
case 1:return a.$1(c)
case 2:return a.$2(c,d)
case 3:return a.$3(c,d,e)
case 4:return a.$4(c,d,e,f)}throw A.b(A.wi("Unsupported number of arguments for wrapped closure"))},
dz(a,b){var s
if(a==null)return null
s=a.$identity
if(!!s)return s
s=A.Dr(a,b)
a.$identity=s
return s},
Dr(a,b){var s
switch(b){case 0:s=a.$0
break
case 1:s=a.$1
break
case 2:s=a.$2
break
case 3:s=a.$3
break
case 4:s=a.$4
break
default:s=null}if(s!=null)return s.bind(a)
return function(c,d,e){return function(f,g,h,i){return e(c,d,f,g,h,i)}}(a,b,A.CD)},
zB(a2){var s,r,q,p,o,n,m,l,k,j,i=a2.co,h=a2.iS,g=a2.iI,f=a2.nDA,e=a2.aI,d=a2.fs,c=a2.cs,b=d[0],a=c[0],a0=i[b],a1=a2.fT
a1.toString
s=h?Object.create(new A.oo().constructor.prototype):Object.create(new A.eW(null,null).constructor.prototype)
s.$initialize=s.constructor
r=h?function static_tear_off(){this.$initialize()}:function tear_off(a3,a4){this.$initialize(a3,a4)}
s.constructor=r
r.prototype=s
s.$_name=b
s.$_target=a0
q=!h
if(q)p=A.we(b,a0,g,f)
else{s.$static_name=b
p=a0}s.$S=A.zx(a1,h,g)
s[a]=p
for(o=p,n=1;n<d.length;++n){m=d[n]
if(typeof m=="string"){l=i[m]
k=m
m=l}else k=""
j=c[n]
if(j!=null){if(q)m=A.we(k,m,g,f)
s[j]=m}if(n===e)o=m}s.$C=o
s.$R=a2.rC
s.$D=a2.dV
return r},
zx(a,b,c){if(typeof a=="number")return a
if(typeof a=="string"){if(b)throw A.b("Cannot compute signature for static tearoff.")
return function(d,e){return function(){return e(this,d)}}(a,A.zt)}throw A.b("Error in functionType of tearoff")},
zy(a,b,c,d){var s=A.wb
switch(b?-1:a){case 0:return function(e,f){return function(){return f(this)[e]()}}(c,s)
case 1:return function(e,f){return function(g){return f(this)[e](g)}}(c,s)
case 2:return function(e,f){return function(g,h){return f(this)[e](g,h)}}(c,s)
case 3:return function(e,f){return function(g,h,i){return f(this)[e](g,h,i)}}(c,s)
case 4:return function(e,f){return function(g,h,i,j){return f(this)[e](g,h,i,j)}}(c,s)
case 5:return function(e,f){return function(g,h,i,j,k){return f(this)[e](g,h,i,j,k)}}(c,s)
default:return function(e,f){return function(){return e.apply(f(this),arguments)}}(d,s)}},
we(a,b,c,d){if(c)return A.zA(a,b,d)
return A.zy(b.length,d,a,b)},
zz(a,b,c,d){var s=A.wb,r=A.zu
switch(b?-1:a){case 0:throw A.b(new A.j0("Intercepted function with no arguments."))
case 1:return function(e,f,g){return function(){return f(this)[e](g(this))}}(c,r,s)
case 2:return function(e,f,g){return function(h){return f(this)[e](g(this),h)}}(c,r,s)
case 3:return function(e,f,g){return function(h,i){return f(this)[e](g(this),h,i)}}(c,r,s)
case 4:return function(e,f,g){return function(h,i,j){return f(this)[e](g(this),h,i,j)}}(c,r,s)
case 5:return function(e,f,g){return function(h,i,j,k){return f(this)[e](g(this),h,i,j,k)}}(c,r,s)
case 6:return function(e,f,g){return function(h,i,j,k,l){return f(this)[e](g(this),h,i,j,k,l)}}(c,r,s)
default:return function(e,f,g){return function(){var q=[g(this)]
Array.prototype.push.apply(q,arguments)
return e.apply(f(this),q)}}(d,r,s)}},
zA(a,b,c){var s,r
if($.w9==null)$.w9=A.w8("interceptor")
if($.wa==null)$.wa=A.w8("receiver")
s=b.length
r=A.zz(s,c,a,b)
return r},
vI(a){return A.zB(a)},
zt(a,b){return A.hx(v.typeUniverse,A.ba(a.a),b)},
wb(a){return a.a},
zu(a){return a.b},
w8(a){var s,r,q,p=new A.eW("receiver","interceptor"),o=Object.getOwnPropertyNames(p)
o.$flags=1
s=o
for(o=s.length,r=0;r<o;++r){q=s[r]
if(p[q]===a)return q}throw A.b(A.H("Field name "+a+" not found.",null))},
ub(a){return v.getIsolateTag(a)},
Ei(a,b){var s=$.o
if(s===B.f)return a
return s.iH(a,b)},
yw(){return v.G},
Fi(a,b,c){Object.defineProperty(a,b,{value:c,enumerable:false,writable:true,configurable:true})},
DU(a){var s,r,q,p,o,n=$.yk.$1(a),m=$.u7[n]
if(m!=null){Object.defineProperty(a,v.dispatchPropertyName,{value:m,enumerable:false,writable:true,configurable:true})
return m.i}s=$.uj[n]
if(s!=null)return s
r=v.interceptorsByTag[n]
if(r==null){q=$.yd.$2(a,n)
if(q!=null){m=$.u7[q]
if(m!=null){Object.defineProperty(a,v.dispatchPropertyName,{value:m,enumerable:false,writable:true,configurable:true})
return m.i}s=$.uj[q]
if(s!=null)return s
r=v.interceptorsByTag[q]
n=q}}if(r==null)return null
s=r.prototype
p=n[0]
if(p==="!"){m=A.uo(s)
$.u7[n]=m
Object.defineProperty(a,v.dispatchPropertyName,{value:m,enumerable:false,writable:true,configurable:true})
return m.i}if(p==="~"){$.uj[n]=s
return s}if(p==="-"){o=A.uo(s)
Object.defineProperty(Object.getPrototypeOf(a),v.dispatchPropertyName,{value:o,enumerable:false,writable:true,configurable:true})
return o.i}if(p==="+")return A.ys(a,s)
if(p==="*")throw A.b(A.vb(n))
if(v.leafTags[n]===true){o=A.uo(s)
Object.defineProperty(Object.getPrototypeOf(a),v.dispatchPropertyName,{value:o,enumerable:false,writable:true,configurable:true})
return o.i}else return A.ys(a,s)},
ys(a,b){var s=Object.getPrototypeOf(a)
Object.defineProperty(s,v.dispatchPropertyName,{value:J.vR(b,s,null,null),enumerable:false,writable:true,configurable:true})
return b},
uo(a){return J.vR(a,!1,null,!!a.$iaY)},
DW(a,b,c){var s=b.prototype
if(v.leafTags[a]===true)return A.uo(s)
else return J.vR(s,c,null,null)},
DK(){if(!0===$.vP)return
$.vP=!0
A.DL()},
DL(){var s,r,q,p,o,n,m,l
$.u7=Object.create(null)
$.uj=Object.create(null)
A.DJ()
s=v.interceptorsByTag
r=Object.getOwnPropertyNames(s)
if(typeof window!="undefined"){window
q=function(){}
for(p=0;p<r.length;++p){o=r[p]
n=$.yt.$1(o)
if(n!=null){m=A.DW(o,s[o],n)
if(m!=null){Object.defineProperty(n,v.dispatchPropertyName,{value:m,enumerable:false,writable:true,configurable:true})
q.prototype=n}}}}for(p=0;p<r.length;++p){o=r[p]
if(/^[A-Za-z_]/.test(o)){l=s[o]
s["!"+o]=l
s["~"+o]=l
s["-"+o]=l
s["+"+o]=l
s["*"+o]=l}}},
DJ(){var s,r,q,p,o,n,m=B.aR()
m=A.eP(B.aS,A.eP(B.aT,A.eP(B.a3,A.eP(B.a3,A.eP(B.aU,A.eP(B.aV,A.eP(B.aW(B.a2),m)))))))
if(typeof dartNativeDispatchHooksTransformer!="undefined"){s=dartNativeDispatchHooksTransformer
if(typeof s=="function")s=[s]
if(Array.isArray(s))for(r=0;r<s.length;++r){q=s[r]
if(typeof q=="function")m=q(m)||m}}p=m.getTag
o=m.getUnknownTag
n=m.prototypeForTag
$.yk=new A.ug(p)
$.yd=new A.uh(o)
$.yt=new A.ui(n)},
eP(a,b){return a(b)||b},
BO(a,b){var s
for(s=0;s<a.length;++s)if(!J.z(a[s],b[s]))return!1
return!0},
Dw(a,b){var s=b.length,r=v.rttc[""+s+";"+a]
if(r==null)return null
if(s===0)return r
if(s===r.length)return r.apply(null,b)
return r(b)},
uZ(a,b,c,d,e,f){var s=b?"m":"",r=c?"":"i",q=d?"u":"",p=e?"s":"",o=function(g,h){try{return new RegExp(g,h)}catch(n){return n}}(a,s+r+q+p+f)
if(o instanceof RegExp)return o
throw A.b(A.ai("Illegal RegExp pattern ("+String(o)+")",a,null))},
Ea(a,b,c){var s
if(typeof b=="string")return a.indexOf(b,c)>=0
else if(b instanceof A.fl){s=B.a.a0(a,c)
return b.b.test(s)}else return!J.zg(b,B.a.a0(a,c)).gE(0)},
Dz(a){if(a.indexOf("$",0)>=0)return a.replace(/\$/g,"$$$$")
return a},
yu(a){if(/[[\]{}()*+?.\\^$|]/.test(a))return a.replace(/[[\]{}()*+?.\\^$|]/g,"\\$&")
return a},
hH(a,b,c){var s=A.Eb(a,b,c)
return s},
Eb(a,b,c){var s,r,q
if(b===""){if(a==="")return c
s=a.length
for(r=c,q=0;q<s;++q)r=r+a[q]+c
return r.charCodeAt(0)==0?r:r}if(a.indexOf(b,0)<0)return a
if(a.length<500||c.indexOf("$",0)>=0)return a.split(b).join(c)
return a.replace(new RegExp(A.yu(b),"g"),A.Dz(c))},
CS(a){var s=a.i(0,0)
s.toString
return s},
y9(a){return a},
yx(a,b,c,d){var s,r,q,p,o,n,m
if(c==null)c=A.CP()
for(s=b.e1(0,a),s=new A.jC(s.a,s.b,s.c),r=t.lu,q=0,p="";s.l();){o=s.d
if(o==null)o=r.a(o)
n=o.b
m=n.index
p=p+A.q(A.y9(B.a.t(a,q,m)))+A.q(c.$1(o))
q=m+n[0].length}s=p+A.q(A.y9(B.a.a0(a,q)))
return s.charCodeAt(0)==0?s:s},
Ec(a,b,c,d){var s=a.indexOf(b,d)
if(s<0)return a
return A.yy(a,s,s+b.length,c)},
yy(a,b,c,d){return a.substring(0,b)+d+a.substring(c)},
hk:function hk(a){this.a=a},
N:function N(a,b){this.a=a
this.b=b},
hl:function hl(a,b){this.a=a
this.b=b},
hm:function hm(a,b){this.a=a
this.b=b},
k7:function k7(a,b){this.a=a
this.b=b},
eA:function eA(a,b){this.a=a
this.b=b},
k8:function k8(a,b){this.a=a
this.b=b},
k9:function k9(a,b){this.a=a
this.b=b},
hn:function hn(a,b,c){this.a=a
this.b=b
this.c=c},
ka:function ka(a,b,c){this.a=a
this.b=b
this.c=c},
kb:function kb(a,b,c){this.a=a
this.b=b
this.c=c},
kc:function kc(a,b,c){this.a=a
this.b=b
this.c=c},
kd:function kd(a){this.a=a},
f1:function f1(){},
lQ:function lQ(a,b,c){this.a=a
this.b=b
this.c=c},
bo:function bo(a,b,c){this.a=a
this.b=b
this.$ti=c},
hb:function hb(a,b){this.a=a
this.$ti=b},
eu:function eu(a,b,c){var _=this
_.a=a
_.b=b
_.c=0
_.d=null
_.$ti=c},
f2:function f2(){},
f3:function f3(a,b,c){this.a=a
this.b=b
this.$ti=c},
nh:function nh(){},
fj:function fj(a,b){this.a=a
this.$ti=b},
fA:function fA(){},
pg:function pg(a,b,c,d,e,f){var _=this
_.a=a
_.b=b
_.c=c
_.d=d
_.e=e
_.f=f},
fz:function fz(){},
iv:function iv(a,b,c){this.a=a
this.b=b
this.c=c},
jm:function jm(a){this.a=a},
iO:function iO(a){this.a=a},
fa:function fa(a,b){this.a=a
this.b=b},
hq:function hq(a){this.a=a
this.b=null},
cR:function cR(){},
lB:function lB(){},
lC:function lC(){},
p5:function p5(){},
oo:function oo(){},
eW:function eW(a,b){this.a=a
this.b=b},
j0:function j0(a){this.a=a},
aZ:function aZ(a){var _=this
_.a=0
_.f=_.e=_.d=_.c=_.b=null
_.r=0
_.$ti=a},
np:function np(a){this.a=a},
ns:function ns(a,b){var _=this
_.a=a
_.b=b
_.d=_.c=null},
b_:function b_(a,b){this.a=a
this.$ti=b},
d_:function d_(a,b,c){var _=this
_.a=a
_.b=b
_.c=c
_.d=null},
bW:function bW(a,b){this.a=a
this.$ti=b},
b0:function b0(a,b,c){var _=this
_.a=a
_.b=b
_.c=c
_.d=null},
aF:function aF(a,b){this.a=a
this.$ti=b},
iC:function iC(a,b,c,d){var _=this
_.a=a
_.b=b
_.c=c
_.d=null
_.$ti=d},
fm:function fm(a){var _=this
_.a=0
_.f=_.e=_.d=_.c=_.b=null
_.r=0
_.$ti=a},
ug:function ug(a){this.a=a},
uh:function uh(a){this.a=a},
ui:function ui(a){this.a=a},
hj:function hj(){},
k4:function k4(){},
k3:function k3(){},
k5:function k5(){},
k6:function k6(){},
fl:function fl(a,b){var _=this
_.a=a
_.b=b
_.e=_.d=_.c=null},
ey:function ey(a){this.b=a},
jB:function jB(a,b,c){this.a=a
this.b=b
this.c=c},
jC:function jC(a,b,c){var _=this
_.a=a
_.b=b
_.c=c
_.d=null},
fI:function fI(a,b){this.a=a
this.c=b},
kn:function kn(a,b,c){this.a=a
this.b=b
this.c=c},
t9:function t9(a,b,c){var _=this
_.a=a
_.b=b
_.c=c
_.d=null},
Ed(a){throw A.al(A.wt(a),new Error())},
T(){throw A.al(A.wu(""),new Error())},
yz(){throw A.al(A.Ab(""),new Error())},
vT(){throw A.al(A.wt(""),new Error())},
xe(){var s=new A.jL("")
return s.b=s},
qJ(a){var s=new A.jL(a)
return s.b=s},
jL:function jL(a){this.a=a
this.b=null},
kA(a,b,c){},
vB(a){var s,r,q
if(t.iy.b(a))return a
s=J.aa(a)
r=A.b1(s.gk(a),null,!1,t.z)
for(q=0;q<s.gk(a);++q)r[q]=s.i(a,q)
return r},
Aj(a){return new DataView(new ArrayBuffer(a))},
Ak(a,b,c){var s
A.kA(a,b,c)
s=new DataView(a,b)
return s},
bZ(a,b,c){A.kA(a,b,c)
c=B.b.U(a.byteLength-b,4)
return new Int32Array(a,b,c)},
Al(a){return new Int8Array(a)},
Am(a,b,c){A.kA(a,b,c)
if(c==null)c=B.b.U(a.byteLength-b,4)
return new Uint32Array(a,b,c)},
An(a){return new Uint8Array(a)},
b3(a,b,c){A.kA(a,b,c)
return c==null?new Uint8Array(a,b):new Uint8Array(a,b,c)},
cf(a,b,c){if(a>>>0!==a||a>=c)throw A.b(A.kH(b,a))},
xR(a,b,c){var s
if(!(a>>>0!==a))if(b==null)s=a>c
else s=b>>>0!==b||a>b||b>c
else s=!0
if(s)throw A.b(A.Dx(a,b,c))
if(b==null)return c
return b},
dW:function dW(){},
bD:function bD(){},
fv:function fv(){},
ku:function ku(a){this.a=a},
fu:function fu(){},
dX:function dX(){},
cq:function cq(){},
b2:function b2(){},
iF:function iF(){},
iG:function iG(){},
iH:function iH(){},
iI:function iI(){},
iJ:function iJ(){},
iK:function iK(){},
fw:function fw(){},
fx:function fx(){},
d2:function d2(){},
he:function he(){},
hf:function hf(){},
hg:function hg(){},
hh:function hh(){},
v6(a,b){var s=b.c
return s==null?b.c=A.hv(a,"n",[b.x]):s},
wN(a){var s=a.w
if(s===6||s===7)return A.wN(a.x)
return s===11||s===12},
AF(a){return a.as},
DY(a,b){var s,r=b.length
for(s=0;s<r;++s)if(!a[s].b(b[s]))return!1
return!0},
ap(a){return A.ti(v.typeUniverse,a,!1)},
DN(a,b){var s,r,q,p,o
if(a==null)return null
s=b.y
r=a.Q
if(r==null)r=a.Q=new Map()
q=b.as
p=r.get(q)
if(p!=null)return p
o=A.cG(v.typeUniverse,a.x,s,0)
r.set(q,o)
return o},
cG(a1,a2,a3,a4){var s,r,q,p,o,n,m,l,k,j,i,h,g,f,e,d,c,b,a,a0=a2.w
switch(a0){case 5:case 1:case 2:case 3:case 4:return a2
case 6:s=a2.x
r=A.cG(a1,s,a3,a4)
if(r===s)return a2
return A.xu(a1,r,!0)
case 7:s=a2.x
r=A.cG(a1,s,a3,a4)
if(r===s)return a2
return A.xt(a1,r,!0)
case 8:q=a2.y
p=A.eO(a1,q,a3,a4)
if(p===q)return a2
return A.hv(a1,a2.x,p)
case 9:o=a2.x
n=A.cG(a1,o,a3,a4)
m=a2.y
l=A.eO(a1,m,a3,a4)
if(n===o&&l===m)return a2
return A.vp(a1,n,l)
case 10:k=a2.x
j=a2.y
i=A.eO(a1,j,a3,a4)
if(i===j)return a2
return A.xv(a1,k,i)
case 11:h=a2.x
g=A.cG(a1,h,a3,a4)
f=a2.y
e=A.Da(a1,f,a3,a4)
if(g===h&&e===f)return a2
return A.xs(a1,g,e)
case 12:d=a2.y
a4+=d.length
c=A.eO(a1,d,a3,a4)
o=a2.x
n=A.cG(a1,o,a3,a4)
if(c===d&&n===o)return a2
return A.vq(a1,n,c,!0)
case 13:b=a2.x
if(b<a4)return a2
a=a3[b-a4]
if(a==null)return a2
return a
default:throw A.b(A.hS("Attempted to substitute unexpected RTI kind "+a0))}},
eO(a,b,c,d){var s,r,q,p,o=b.length,n=A.tr(o)
for(s=!1,r=0;r<o;++r){q=b[r]
p=A.cG(a,q,c,d)
if(p!==q)s=!0
n[r]=p}return s?n:b},
Db(a,b,c,d){var s,r,q,p,o,n,m=b.length,l=A.tr(m)
for(s=!1,r=0;r<m;r+=3){q=b[r]
p=b[r+1]
o=b[r+2]
n=A.cG(a,o,c,d)
if(n!==o)s=!0
l.splice(r,3,q,p,n)}return s?l:b},
Da(a,b,c,d){var s,r=b.a,q=A.eO(a,r,c,d),p=b.b,o=A.eO(a,p,c,d),n=b.c,m=A.Db(a,n,c,d)
if(q===r&&o===p&&m===n)return b
s=new A.jT()
s.a=q
s.b=o
s.c=m
return s},
u(a,b){a[v.arrayRti]=b
return a},
kG(a){var s=a.$S
if(s!=null){if(typeof s=="number")return A.DF(s)
return a.$S()}return null},
DM(a,b){var s
if(A.wN(b))if(a instanceof A.cR){s=A.kG(a)
if(s!=null)return s}return A.ba(a)},
ba(a){if(a instanceof A.k)return A.p(a)
if(Array.isArray(a))return A.a5(a)
return A.vE(J.dB(a))},
a5(a){var s=a[v.arrayRti],r=t.dG
if(s==null)return r
if(s.constructor!==r.constructor)return r
return s},
p(a){var s=a.$ti
return s!=null?s:A.vE(a)},
vE(a){var s=a.constructor,r=s.$ccache
if(r!=null)return r
return A.CB(a,s)},
CB(a,b){var s=a instanceof A.cR?Object.getPrototypeOf(Object.getPrototypeOf(a)).constructor:b,r=A.BZ(v.typeUniverse,s.name)
b.$ccache=r
return r},
DF(a){var s,r=v.types,q=r[a]
if(typeof q=="string"){s=A.ti(v.typeUniverse,q,!1)
r[a]=s
return s}return q},
ue(a){return A.bj(A.p(a))},
vO(a){var s=A.kG(a)
return A.bj(s==null?A.ba(a):s)},
vH(a){var s
if(a instanceof A.hj)return a.hS()
s=a instanceof A.cR?A.kG(a):null
if(s!=null)return s
if(t.aJ.b(a))return J.w2(a).a
if(Array.isArray(a))return A.a5(a)
return A.ba(a)},
bj(a){var s=a.r
return s==null?a.r=new A.tg(a):s},
DA(a,b){var s,r,q=b,p=q.length
if(p===0)return t.aK
s=A.hx(v.typeUniverse,A.vH(q[0]),"@<0>")
for(r=1;r<p;++r)s=A.xx(v.typeUniverse,s,A.vH(q[r]))
return A.hx(v.typeUniverse,s,a)},
bl(a){return A.bj(A.ti(v.typeUniverse,a,!1))},
CA(a){var s=this
s.b=A.D7(s)
return s.b(a)},
D7(a){var s,r,q,p
if(a===t.K)return A.CJ
if(A.dC(a))return A.CN
s=a.w
if(s===6)return A.Cy
if(s===1)return A.xZ
if(s===7)return A.CE
r=A.D6(a)
if(r!=null)return r
if(s===8){q=a.x
if(a.y.every(A.dC)){a.f="$i"+q
if(q==="t")return A.CH
if(a===t.m)return A.CG
return A.CM}}else if(s===10){p=A.Dw(a.x,a.y)
return p==null?A.xZ:p}return A.Cw},
D6(a){if(a.w===8){if(a===t.S)return A.hD
if(a===t.i||a===t.q)return A.CI
if(a===t.N)return A.CL
if(a===t.y)return A.kC}return null},
Cz(a){var s=this,r=A.Cv
if(A.dC(s))r=A.Cc
else if(s===t.K)r=A.Cb
else if(A.eR(s)){r=A.Cx
if(s===t.I)r=A.vx
else if(s===t.T)r=A.ky
else if(s===t.o9)r=A.vw
else if(s===t.jh)r=A.Ca
else if(s===t.jX)r=A.xO
else if(s===t.mU)r=A.vy}else if(s===t.S)r=A.O
else if(s===t.N)r=A.ak
else if(s===t.y)r=A.aV
else if(s===t.q)r=A.C9
else if(s===t.i)r=A.bx
else if(s===t.m)r=A.P
s.a=r
return s.a(a)},
Cw(a){var s=this
if(a==null)return A.eR(s)
return A.DS(v.typeUniverse,A.DM(a,s),s)},
Cy(a){if(a==null)return!0
return this.x.b(a)},
CM(a){var s,r=this
if(a==null)return A.eR(r)
s=r.f
if(a instanceof A.k)return!!a[s]
return!!J.dB(a)[s]},
CH(a){var s,r=this
if(a==null)return A.eR(r)
if(typeof a!="object")return!1
if(Array.isArray(a))return!0
s=r.f
if(a instanceof A.k)return!!a[s]
return!!J.dB(a)[s]},
CG(a){var s=this
if(a==null)return!1
if(typeof a=="object"){if(a instanceof A.k)return!!a[s.f]
return!0}if(typeof a=="function")return!0
return!1},
xY(a){if(typeof a=="object"){if(a instanceof A.k)return t.m.b(a)
return!0}if(typeof a=="function")return!0
return!1},
Cv(a){var s=this
if(a==null){if(A.eR(s))return a}else if(s.b(a))return a
throw A.al(A.xU(a,s),new Error())},
Cx(a){var s=this
if(a==null||s.b(a))return a
throw A.al(A.xU(a,s),new Error())},
xU(a,b){return new A.ht("TypeError: "+A.xh(a,A.b8(b,null)))},
xh(a,b){return A.ie(a)+": type '"+A.b8(A.vH(a),null)+"' is not a subtype of type '"+b+"'"},
bi(a,b){return new A.ht("TypeError: "+A.xh(a,b))},
CE(a){var s=this
return s.x.b(a)||A.v6(v.typeUniverse,s).b(a)},
CJ(a){return a!=null},
Cb(a){if(a!=null)return a
throw A.al(A.bi(a,"Object"),new Error())},
CN(a){return!0},
Cc(a){return a},
xZ(a){return!1},
kC(a){return!0===a||!1===a},
aV(a){if(!0===a)return!0
if(!1===a)return!1
throw A.al(A.bi(a,"bool"),new Error())},
vw(a){if(!0===a)return!0
if(!1===a)return!1
if(a==null)return a
throw A.al(A.bi(a,"bool?"),new Error())},
bx(a){if(typeof a=="number")return a
throw A.al(A.bi(a,"double"),new Error())},
xO(a){if(typeof a=="number")return a
if(a==null)return a
throw A.al(A.bi(a,"double?"),new Error())},
hD(a){return typeof a=="number"&&Math.floor(a)===a},
O(a){if(typeof a=="number"&&Math.floor(a)===a)return a
throw A.al(A.bi(a,"int"),new Error())},
vx(a){if(typeof a=="number"&&Math.floor(a)===a)return a
if(a==null)return a
throw A.al(A.bi(a,"int?"),new Error())},
CI(a){return typeof a=="number"},
C9(a){if(typeof a=="number")return a
throw A.al(A.bi(a,"num"),new Error())},
Ca(a){if(typeof a=="number")return a
if(a==null)return a
throw A.al(A.bi(a,"num?"),new Error())},
CL(a){return typeof a=="string"},
ak(a){if(typeof a=="string")return a
throw A.al(A.bi(a,"String"),new Error())},
ky(a){if(typeof a=="string")return a
if(a==null)return a
throw A.al(A.bi(a,"String?"),new Error())},
P(a){if(A.xY(a))return a
throw A.al(A.bi(a,"JSObject"),new Error())},
vy(a){if(a==null)return a
if(A.xY(a))return a
throw A.al(A.bi(a,"JSObject?"),new Error())},
y5(a,b){var s,r,q
for(s="",r="",q=0;q<a.length;++q,r=", ")s+=r+A.b8(a[q],b)
return s},
D0(a,b){var s,r,q,p,o,n,m=a.x,l=a.y
if(""===m)return"("+A.y5(l,b)+")"
s=l.length
r=m.split(",")
q=r.length-s
for(p="(",o="",n=0;n<s;++n,o=", "){p+=o
if(q===0)p+="{"
p+=A.b8(l[n],b)
if(q>=0)p+=" "+r[q];++q}return p+"})"},
xW(a1,a2,a3){var s,r,q,p,o,n,m,l,k,j,i,h,g,f,e,d,c,b,a=", ",a0=null
if(a3!=null){s=a3.length
if(a2==null)a2=A.u([],t.s)
else a0=a2.length
r=a2.length
for(q=s;q>0;--q)a2.push("T"+(r+q))
for(p=t.X,o="<",n="",q=0;q<s;++q,n=a){o=o+n+a2[a2.length-1-q]
m=a3[q]
l=m.w
if(!(l===2||l===3||l===4||l===5||m===p))o+=" extends "+A.b8(m,a2)}o+=">"}else o=""
p=a1.x
k=a1.y
j=k.a
i=j.length
h=k.b
g=h.length
f=k.c
e=f.length
d=A.b8(p,a2)
for(c="",b="",q=0;q<i;++q,b=a)c+=b+A.b8(j[q],a2)
if(g>0){c+=b+"["
for(b="",q=0;q<g;++q,b=a)c+=b+A.b8(h[q],a2)
c+="]"}if(e>0){c+=b+"{"
for(b="",q=0;q<e;q+=3,b=a){c+=b
if(f[q+1])c+="required "
c+=A.b8(f[q+2],a2)+" "+f[q]}c+="}"}if(a0!=null){a2.toString
a2.length=a0}return o+"("+c+") => "+d},
b8(a,b){var s,r,q,p,o,n,m=a.w
if(m===5)return"erased"
if(m===2)return"dynamic"
if(m===3)return"void"
if(m===1)return"Never"
if(m===4)return"any"
if(m===6){s=a.x
r=A.b8(s,b)
q=s.w
return(q===11||q===12?"("+r+")":r)+"?"}if(m===7)return"FutureOr<"+A.b8(a.x,b)+">"
if(m===8){p=A.Df(a.x)
o=a.y
return o.length>0?p+("<"+A.y5(o,b)+">"):p}if(m===10)return A.D0(a,b)
if(m===11)return A.xW(a,b,null)
if(m===12)return A.xW(a.x,b,a.y)
if(m===13){n=a.x
return b[b.length-1-n]}return"?"},
Df(a){var s=A.yC(a)
if(s!=null)return s
return"minified:"+a},
C_(a,b){var s=a.tR[b]
while(typeof s=="string")s=a.tR[s]
return s},
BZ(a,b){var s,r,q,p,o,n=a.eT,m=n[b]
if(m==null)return A.ti(a,b,!1)
else if(typeof m=="number"){s=m
r=A.hw(a,5,"#")
q=A.tr(s)
for(p=0;p<s;++p)q[p]=r
o=A.hv(a,b,q)
n[b]=o
return o}else return m},
BY(a,b){return A.xL(a.tR,b)},
BX(a,b){return A.xL(a.eT,b)},
ti(a,b,c){var s,r=a.eC,q=r.get(b)
if(q!=null)return q
s=A.xw(a,null,b,!1)
r.set(b,s)
return s},
hx(a,b,c){var s,r,q=b.z
if(q==null)q=b.z=new Map()
s=q.get(c)
if(s!=null)return s
r=A.xw(a,b,c,!0)
q.set(c,r)
return r},
xx(a,b,c){var s,r,q,p=b.Q
if(p==null)p=b.Q=new Map()
s=c.as
r=p.get(s)
if(r!=null)return r
q=A.vp(a,b,c.w===9?c.y:[c])
p.set(s,q)
return q},
xw(a,b,c,d){return A.BM(A.BG(a,b,c,d))},
cE(a,b){b.a=A.Cz
b.b=A.CA
return b},
hw(a,b,c){var s,r,q=a.eC.get(c)
if(q!=null)return q
s=new A.bq(null,null)
s.w=b
s.as=c
r=A.cE(a,s)
a.eC.set(c,r)
return r},
xu(a,b,c){var s,r=b.as+"?",q=a.eC.get(r)
if(q!=null)return q
s=A.BV(a,b,r,c)
a.eC.set(r,s)
return s},
BV(a,b,c,d){var s,r,q
if(d){s=b.w
r=!0
if(!A.dC(b))if(!(b===t.P||b===t.v))if(s!==6)r=s===7&&A.eR(b.x)
if(r)return b
else if(s===1)return t.P}q=new A.bq(null,null)
q.w=6
q.x=b
q.as=c
return A.cE(a,q)},
xt(a,b,c){var s,r=b.as+"/",q=a.eC.get(r)
if(q!=null)return q
s=A.BT(a,b,r,c)
a.eC.set(r,s)
return s},
BT(a,b,c,d){var s,r
if(d){s=b.w
if(A.dC(b)||b===t.K)return b
else if(s===1)return A.hv(a,"n",[b])
else if(b===t.P||b===t.v)return t.gK}r=new A.bq(null,null)
r.w=7
r.x=b
r.as=c
return A.cE(a,r)},
BW(a,b){var s,r,q=""+b+"^",p=a.eC.get(q)
if(p!=null)return p
s=new A.bq(null,null)
s.w=13
s.x=b
s.as=q
r=A.cE(a,s)
a.eC.set(q,r)
return r},
hu(a){var s,r,q,p=a.length
for(s="",r="",q=0;q<p;++q,r=",")s+=r+a[q].as
return s},
BS(a){var s,r,q,p,o,n=a.length
for(s="",r="",q=0;q<n;q+=3,r=","){p=a[q]
o=a[q+1]?"!":":"
s+=r+p+o+a[q+2].as}return s},
hv(a,b,c){var s,r,q,p=b
if(c.length>0)p+="<"+A.hu(c)+">"
s=a.eC.get(p)
if(s!=null)return s
r=new A.bq(null,null)
r.w=8
r.x=b
r.y=c
if(c.length>0)r.c=c[0]
r.as=p
q=A.cE(a,r)
a.eC.set(p,q)
return q},
vp(a,b,c){var s,r,q,p,o,n
if(b.w===9){s=b.x
r=b.y.concat(c)}else{r=c
s=b}q=s.as+(";<"+A.hu(r)+">")
p=a.eC.get(q)
if(p!=null)return p
o=new A.bq(null,null)
o.w=9
o.x=s
o.y=r
o.as=q
n=A.cE(a,o)
a.eC.set(q,n)
return n},
xv(a,b,c){var s,r,q="+"+(b+"("+A.hu(c)+")"),p=a.eC.get(q)
if(p!=null)return p
s=new A.bq(null,null)
s.w=10
s.x=b
s.y=c
s.as=q
r=A.cE(a,s)
a.eC.set(q,r)
return r},
xs(a,b,c){var s,r,q,p,o,n=b.as,m=c.a,l=m.length,k=c.b,j=k.length,i=c.c,h=i.length,g="("+A.hu(m)
if(j>0){s=l>0?",":""
g+=s+"["+A.hu(k)+"]"}if(h>0){s=l>0?",":""
g+=s+"{"+A.BS(i)+"}"}r=n+(g+")")
q=a.eC.get(r)
if(q!=null)return q
p=new A.bq(null,null)
p.w=11
p.x=b
p.y=c
p.as=r
o=A.cE(a,p)
a.eC.set(r,o)
return o},
vq(a,b,c,d){var s,r=b.as+("<"+A.hu(c)+">"),q=a.eC.get(r)
if(q!=null)return q
s=A.BU(a,b,c,r,d)
a.eC.set(r,s)
return s},
BU(a,b,c,d,e){var s,r,q,p,o,n,m,l
if(e){s=c.length
r=A.tr(s)
for(q=0,p=0;p<s;++p){o=c[p]
if(o.w===1){r[p]=o;++q}}if(q>0){n=A.cG(a,b,r,0)
m=A.eO(a,c,r,0)
return A.vq(a,n,m,c!==m)}}l=new A.bq(null,null)
l.w=12
l.x=b
l.y=c
l.as=d
return A.cE(a,l)},
BG(a,b,c,d){return{u:a,e:b,r:c,s:[],p:0,n:d}},
BM(a){var s,r,q,p,o,n,m,l=a.r,k=a.s
for(s=l.length,r=0;r<s;){q=l.charCodeAt(r)
if(q>=48&&q<=57)r=A.BI(r+1,q,l,k)
else if((((q|32)>>>0)-97&65535)<26||q===95||q===36||q===124)r=A.xo(a,r,l,k,!1)
else if(q===46)r=A.xo(a,r,l,k,!0)
else{++r
switch(q){case 44:break
case 58:k.push(!1)
break
case 33:k.push(!0)
break
case 59:k.push(A.dr(a.u,a.e,k.pop()))
break
case 94:k.push(A.BW(a.u,k.pop()))
break
case 35:k.push(A.hw(a.u,5,"#"))
break
case 64:k.push(A.hw(a.u,2,"@"))
break
case 126:k.push(A.hw(a.u,3,"~"))
break
case 60:k.push(a.p)
a.p=k.length
break
case 62:A.BK(a,k)
break
case 38:A.BJ(a,k)
break
case 63:p=a.u
k.push(A.xu(p,A.dr(p,a.e,k.pop()),a.n))
break
case 47:p=a.u
k.push(A.xt(p,A.dr(p,a.e,k.pop()),a.n))
break
case 40:k.push(-3)
k.push(a.p)
a.p=k.length
break
case 41:A.BH(a,k)
break
case 91:k.push(a.p)
a.p=k.length
break
case 93:o=k.splice(a.p)
A.xp(a.u,a.e,o)
a.p=k.pop()
k.push(o)
k.push(-1)
break
case 123:k.push(a.p)
a.p=k.length
break
case 125:o=k.splice(a.p)
A.BN(a.u,a.e,o)
a.p=k.pop()
k.push(o)
k.push(-2)
break
case 43:n=l.indexOf("(",r)
k.push(l.substring(r,n))
k.push(-4)
k.push(a.p)
a.p=k.length
r=n+1
break
default:throw"Bad character "+q}}}m=k.pop()
return A.dr(a.u,a.e,m)},
BI(a,b,c,d){var s,r,q=b-48
for(s=c.length;a<s;++a){r=c.charCodeAt(a)
if(!(r>=48&&r<=57))break
q=q*10+(r-48)}d.push(q)
return a},
xo(a,b,c,d,e){var s,r,q,p,o,n,m=b+1
for(s=c.length;m<s;++m){r=c.charCodeAt(m)
if(r===46){if(e)break
e=!0}else{if(!((((r|32)>>>0)-97&65535)<26||r===95||r===36||r===124))q=r>=48&&r<=57
else q=!0
if(!q)break}}p=c.substring(b,m)
if(e){s=a.u
o=a.e
if(o.w===9)o=o.x
n=A.C_(s,o.x)[p]
if(n==null)A.r('No "'+p+'" in "'+A.AF(o)+'"')
d.push(A.hx(s,o,n))}else d.push(p)
return m},
BK(a,b){var s,r=a.u,q=A.xn(a,b),p=b.pop()
if(typeof p=="string")b.push(A.hv(r,p,q))
else{s=A.dr(r,a.e,p)
switch(s.w){case 11:b.push(A.vq(r,s,q,a.n))
break
default:b.push(A.vp(r,s,q))
break}}},
BH(a,b){var s,r,q,p=a.u,o=b.pop(),n=null,m=null
if(typeof o=="number")switch(o){case-1:n=b.pop()
break
case-2:m=b.pop()
break
default:b.push(o)
break}else b.push(o)
s=A.xn(a,b)
o=b.pop()
switch(o){case-3:o=b.pop()
if(n==null)n=p.sEA
if(m==null)m=p.sEA
r=A.dr(p,a.e,o)
q=new A.jT()
q.a=s
q.b=n
q.c=m
b.push(A.xs(p,r,q))
return
case-4:b.push(A.xv(p,b.pop(),s))
return
default:throw A.b(A.hS("Unexpected state under `()`: "+A.q(o)))}},
BJ(a,b){var s=b.pop()
if(0===s){b.push(A.hw(a.u,1,"0&"))
return}if(1===s){b.push(A.hw(a.u,4,"1&"))
return}throw A.b(A.hS("Unexpected extended operation "+A.q(s)))},
xn(a,b){var s=b.splice(a.p)
A.xp(a.u,a.e,s)
a.p=b.pop()
return s},
dr(a,b,c){if(typeof c=="string")return A.hv(a,c,a.sEA)
else if(typeof c=="number"){b.toString
return A.BL(a,b,c)}else return c},
xp(a,b,c){var s,r=c.length
for(s=0;s<r;++s)c[s]=A.dr(a,b,c[s])},
BN(a,b,c){var s,r=c.length
for(s=2;s<r;s+=3)c[s]=A.dr(a,b,c[s])},
BL(a,b,c){var s,r,q=b.w
if(q===9){if(c===0)return b.x
s=b.y
r=s.length
if(c<=r)return s[c-1]
c-=r
b=b.x
q=b.w}else if(c===0)return b
if(q!==8)throw A.b(A.hS("Indexed base must be an interface type"))
s=b.y
if(c<=s.length)return s[c-1]
throw A.b(A.hS("Bad index "+c+" for "+b.j(0)))},
DS(a,b,c){var s,r=b.d
if(r==null)r=b.d=new Map()
s=r.get(c)
if(s==null){s=A.ax(a,b,null,c,null)
r.set(c,s)}return s},
ax(a,b,c,d,e){var s,r,q,p,o,n,m,l,k,j,i
if(b===d)return!0
if(A.dC(d))return!0
s=b.w
if(s===4)return!0
if(A.dC(b))return!1
if(b.w===1)return!0
r=s===13
if(r)if(A.ax(a,c[b.x],c,d,e))return!0
q=d.w
p=t.P
if(b===p||b===t.v){if(q===7)return A.ax(a,b,c,d.x,e)
return d===p||d===t.v||q===6}if(d===t.K){if(s===7)return A.ax(a,b.x,c,d,e)
return s!==6}if(s===7){if(!A.ax(a,b.x,c,d,e))return!1
return A.ax(a,A.v6(a,b),c,d,e)}if(s===6)return A.ax(a,p,c,d,e)&&A.ax(a,b.x,c,d,e)
if(q===7){if(A.ax(a,b,c,d.x,e))return!0
return A.ax(a,b,c,A.v6(a,d),e)}if(q===6)return A.ax(a,b,c,p,e)||A.ax(a,b,c,d.x,e)
if(r)return!1
p=s!==11
if((!p||s===12)&&d===t.gY)return!0
o=s===10
if(o&&d===t.lZ)return!0
if(q===12){if(b===t.g)return!0
if(s!==12)return!1
n=b.y
m=d.y
l=n.length
if(l!==m.length)return!1
c=c==null?n:n.concat(c)
e=e==null?m:m.concat(e)
for(k=0;k<l;++k){j=n[k]
i=m[k]
if(!A.ax(a,j,c,i,e)||!A.ax(a,i,e,j,c))return!1}return A.xX(a,b.x,c,d.x,e)}if(q===11){if(b===t.g)return!0
if(p)return!1
return A.xX(a,b,c,d,e)}if(s===8){if(q!==8)return!1
return A.CF(a,b,c,d,e)}if(o&&q===10)return A.CK(a,b,c,d,e)
return!1},
xX(a3,a4,a5,a6,a7){var s,r,q,p,o,n,m,l,k,j,i,h,g,f,e,d,c,b,a,a0,a1,a2
if(!A.ax(a3,a4.x,a5,a6.x,a7))return!1
s=a4.y
r=a6.y
q=s.a
p=r.a
o=q.length
n=p.length
if(o>n)return!1
m=n-o
l=s.b
k=r.b
j=l.length
i=k.length
if(o+j<n+i)return!1
for(h=0;h<o;++h){g=q[h]
if(!A.ax(a3,p[h],a7,g,a5))return!1}for(h=0;h<m;++h){g=l[h]
if(!A.ax(a3,p[o+h],a7,g,a5))return!1}for(h=0;h<i;++h){g=l[m+h]
if(!A.ax(a3,k[h],a7,g,a5))return!1}f=s.c
e=r.c
d=f.length
c=e.length
for(b=0,a=0;a<c;a+=3){a0=e[a]
for(;;){if(b>=d)return!1
a1=f[b]
b+=3
if(a0<a1)return!1
a2=f[b-2]
if(a1<a0){if(a2)return!1
continue}g=e[a+1]
if(a2&&!g)return!1
g=f[b-1]
if(!A.ax(a3,e[a+2],a7,g,a5))return!1
break}}while(b<d){if(f[b+1])return!1
b+=3}return!0},
CF(a,b,c,d,e){var s,r,q,p,o,n=b.x,m=d.x
while(n!==m){s=a.tR[n]
if(s==null)return!1
if(typeof s=="string"){n=s
continue}r=s[m]
if(r==null)return!1
q=r.length
p=q>0?new Array(q):v.typeUniverse.sEA
for(o=0;o<q;++o)p[o]=A.hx(a,b,r[o])
return A.xN(a,p,null,c,d.y,e)}return A.xN(a,b.y,null,c,d.y,e)},
xN(a,b,c,d,e,f){var s,r=b.length
for(s=0;s<r;++s)if(!A.ax(a,b[s],d,e[s],f))return!1
return!0},
CK(a,b,c,d,e){var s,r=b.y,q=d.y,p=r.length
if(p!==q.length)return!1
if(b.x!==d.x)return!1
for(s=0;s<p;++s)if(!A.ax(a,r[s],c,q[s],e))return!1
return!0},
eR(a){var s=a.w,r=!0
if(!(a===t.P||a===t.v))if(!A.dC(a))if(s!==6)r=s===7&&A.eR(a.x)
return r},
dC(a){var s=a.w
return s===2||s===3||s===4||s===5||a===t.X},
xL(a,b){var s,r,q=Object.keys(b),p=q.length
for(s=0;s<p;++s){r=q[s]
a[r]=b[r]}},
tr(a){return a>0?new Array(a):v.typeUniverse.sEA},
bq:function bq(a,b){var _=this
_.a=a
_.b=b
_.r=_.f=_.d=_.c=null
_.w=0
_.as=_.Q=_.z=_.y=_.x=null},
jT:function jT(){this.c=this.b=this.a=null},
tg:function tg(a){this.a=a},
jP:function jP(){},
ht:function ht(a){this.a=a},
B9(){var s,r,q
if(self.scheduleImmediate!=null)return A.Dh()
if(self.MutationObserver!=null&&self.document!=null){s={}
r=self.document.createElement("div")
q=self.document.createElement("span")
s.a=null
new self.MutationObserver(A.dz(new A.qp(s),1)).observe(r,{childList:true})
return new A.qo(s,r,q)}else if(self.setImmediate!=null)return A.Di()
return A.Dj()},
Ba(a){self.scheduleImmediate(A.dz(new A.qq(a),0))},
Bb(a){self.setImmediate(A.dz(new A.qr(a),0))},
Bc(a){A.x0(B.a6,a)},
x0(a,b){var s=B.b.U(a.a,1000)
return A.BR(s<0?0:s,b)},
BR(a,b){var s=new A.te()
s.kM(a,b)
return s},
i(a){return new A.fX(new A.l($.o,a.h("l<0>")),a.h("fX<0>"))},
h(a,b){a.$2(0,null)
b.b=!0
return b.a},
a(a,b){A.xP(a,b)},
f(a,b){b.V(a)},
e(a,b){b.b7(A.E(a),A.M(a))},
xP(a,b){var s,r,q=new A.ty(b),p=new A.tz(b)
if(a instanceof A.l)a.io(q,p,t.z)
else{s=t.z
if(a instanceof A.l)a.bb(q,p,s)
else{r=new A.l($.o,t._)
r.a=8
r.c=a
r.io(q,p,s)}}},
d(a){var s=function(b,c){return function(d,e){while(true){try{b(d,e)
break}catch(q){e=q
d=c}}}}(a,1),r=$.o
return r.cV(r,new A.u1(s),t.H,t.S,t.z)},
kz(a,b,c){var s,r,q
if(b===0){s=c.c
if(s!=null)s.bU(null)
else c.a.n()
return}else if(b===1){s=c.c
if(s!=null){r=A.E(a)
q=A.M(a)
s.ab(new A.a2(r,q))}else{s=c.a
s.af(A.E(a),A.M(a))
s.n()}return}if(a instanceof A.ha){if(c.c!=null){b.$2(2,null)
return}s=a.b
if(s===0){c.a.q(0,a.a)
A.kJ(new A.tw(c,b))
return}else if(s===1){c.a.e0(a.a,!1).aK(new A.tx(c,b),t.P)
return}}A.xP(a,b)},
D9(a){var s=a.a
return new A.a4(s,A.p(s).h("a4<1>"))},
Bd(a,b){var s=null,r=new A.jE(A.bG(s,s,s,s,!1,b),b.h("jE<0>"))
r.kH(a,b)
return r},
CQ(a,b){return A.Bd(a,b)},
By(a){return new A.ha(a,1)},
xl(a){return new A.ha(a,0)},
xr(a,b,c){return 0},
ch(a){var s
if(t.C.b(a)){s=a.gbz()
if(s!=null)return s}return B.t},
zX(a,b){var s=new A.l($.o,b.h("l<0>"))
A.jk(B.a6,new A.mN(a,s))
return s},
dP(a,b){var s,r,q,p,o,n,m,l=null
try{l=a.$0()}catch(q){s=A.E(q)
r=A.M(q)
p=new A.l($.o,b.h("l<0>"))
o=s
n=r
m=A.dw(o,n)
if(m==null)o=new A.a2(o,n==null?A.ch(o):n)
else o=m
p.T(o)
return p}return b.h("n<0>").b(l)?l:A.bK(l,b)},
mM(a,b){var s=a==null?b.a(a):a,r=new A.l($.o,b.h("l<0>"))
r.aD(s)
return r},
mO(a,b){var s,r,q,p,o,n,m,l,k,j,i={},h=null,g=!1,f=new A.l($.o,b.h("l<t<0>>"))
i.a=null
i.b=0
i.c=i.d=null
s=new A.mQ(i,h,g,f)
try{for(n=J.a0(a),m=t.P;n.l();){r=n.gp()
q=i.b
r.bb(new A.mP(i,q,f,b,h,g),s,m);++i.b}n=i.b
if(n===0){n=f
n.bU(A.u([],b.h("w<0>")))
return n}i.a=A.b1(n,null,!1,b.h("0?"))}catch(l){p=A.E(l)
o=A.M(l)
if(i.b===0||g){n=f
m=p
k=o
j=A.dw(m,k)
if(j==null)m=new A.a2(m,k==null?A.ch(m):k)
else m=j
n.T(m)
return n}else{i.d=p
i.c=o}}return f},
im(a,b,c,d){var s=new A.mG(d,null,b,c),r=$.o,q=new A.l(r,c.h("l<0>"))
if(r!==B.f)s=r.cV(r,s,c.h("0/"),t.K,t.l)
a.ck(new A.bg(q,2,null,s,a.$ti.h("@<1>").I(c).h("bg<1,2>")))
return q},
uT(a,b){var s,r,q,p=A.u([],b.h("w<bL<0>>"))
for(s=a.length,r=b.h("bL<0>"),q=0;q<a.length;a.length===s||(0,A.a6)(a),++q)p.push(new A.bL(a[q],r))
if(p.length===0)return A.mM(A.u([],b.h("w<0>")),b.h("t<0>"))
s=new A.l($.o,b.h("l<t<0>>"))
A.xi(p,new A.mH(new A.L(s,b.h("L<t<0>>")),p,b))
return s},
CU(a){return a!=null},
zW(a,b,c){var s=b.h("@<0>").I(c),r=new A.l($.o,s.h("l<+(1,2)>")),q=new A.bL(a.a,b.h("bL<0>")),p=new A.bL(a.b,c.h("bL<0>"))
A.xi(A.u([q,p],t.dB),new A.mL(new A.L(r,s.h("L<+(1,2)>")),q,p))
return r},
xi(a,b){var s,r={},q=r.a=r.b=0,p=new A.rf(r,a,b)
for(s=a.length;q<a.length;a.length===s||(0,A.a6)(a),++q)a[q].mm(p)},
dw(a,b){var s,r,q,p=$.o
if(p===B.f)return null
s=p.lb(p,a,b)
if(s==null)return null
r=s.a
q=s.b
if(t.C.b(r))A.iV(r,q)
return s},
aw(a,b){var s
if($.o!==B.f){s=A.dw(a,b)
if(s!=null)return s}if(b==null)if(t.C.b(a)){b=a.gbz()
if(b==null){A.iV(a,B.t)
b=B.t}}else b=B.t
else if(t.C.b(a))A.iV(a,b)
return new A.a2(a,b)},
Bs(a,b,c){var s=new A.l(b,c.h("l<0>"))
s.a=8
s.c=a
return s},
bK(a,b){var s=new A.l($.o,b.h("l<0>"))
s.a=8
s.c=a
return s},
rl(a,b,c){var s,r,q,p,o={},n=o.a=a
while(s=n.a,(s&4)!==0){n=n.c
o.a=n}if(n===b){s=A.e7()
b.T(new A.a2(new A.a1(!0,n,null,"Cannot complete a future with itself"),s))
return}r=b.a&1
s=n.a=s|r
if((s&24)===0){q=b.c
b.a=b.a&1|4
b.c=n
n.i4(q)
return}if(!c)if(b.c==null)n=(s&16)===0||r!==0
else n=!1
else n=!0
if(n){q=b.cW()
b.dH(o.a)
A.dp(b,q)
return}b.a^=2
p=b.b
p.bD(p,new A.rm(o,b))},
dp(a,b){var s,r,q,p,o,n,m,l,k,j,i,h,g={},f=g.a=a
for(;;){s={}
r=f.a
q=(r&16)===0
p=!q
if(b==null){if(p&&(r&1)===0){r=f.c
f=f.b
f.bg(f,r.a,r.b)}return}s.a=b
o=b.a
for(f=b;o!=null;f=o,o=n){f.a=null
A.dp(g.a,f)
s.a=o
n=o.a}r=g.a
m=r.c
s.b=p
s.c=m
if(q){l=f.c
l=(l&1)!==0||(l&15)===8}else l=!0
if(l){k=f.b.b
if(p&&r.b.ax!=k.ax){f=r.b
f.bg(f,m.a,m.b)
return}j=$.o
if(j!==k)$.o=k
else j=null
f=f.c
if((f&15)===8)new A.rq(s,g,p).$0()
else if(q){if((f&1)!==0)new A.rp(s,m).$0()}else if((f&2)!==0)new A.ro(g,s).$0()
if(j!=null)$.o=j
f=s.c
if(f instanceof A.l){r=s.a.$ti
r=r.h("n<2>").b(f)||!r.y[1].b(f)}else r=!1
if(r){i=s.a.b
if((f.a&24)!==0){h=i.c
i.c=null
b=i.dQ(h)
i.a=f.a&30|i.a&1
i.c=f.c
g.a=f
continue}else A.rl(f,i,!0)
return}}i=s.a.b
h=i.c
i.c=null
b=i.dQ(h)
f=s.b
r=s.c
if(!f){i.a=8
i.c=r}else{i.a=i.a&1|16
i.c=r}g.a=i
f=i}},
y3(a,b){if(t.ng.b(a))return b.cV(b,a,t.z,t.K,t.l)
if(t.mq.b(a))return b.c0(b,a,t.z,t.K)
throw A.b(A.aW(a,"onError",u.w))},
CT(){var s,r
for(s=$.eM;s!=null;s=$.eM){$.hF=null
r=s.b
$.eM=r
if(r==null)$.hE=null
s.a.$0()}},
D8(){$.vF=!0
try{A.CT()}finally{$.hF=null
$.vF=!1
if($.eM!=null)$.vW().$1(A.ye())}},
y7(a){var s=new A.jD(a),r=$.hE
if(r==null){$.eM=$.hE=s
if(!$.vF)$.vW().$1(A.ye())}else $.hE=r.b=s},
D5(a){var s,r,q,p=$.eM
if(p==null){A.y7(a)
$.hF=$.hE
return}s=new A.jD(a)
r=$.hF
if(r==null){s.b=p
$.eM=$.hF=s}else{q=r.b
s.b=q
$.hF=r.b=s
if(q==null)$.hE=s}},
kJ(a){var s=$.o
if(B.f===s){A.vG(B.f,a)
return}if(s.y==null&&s.ax==null){A.vG(s,s.b3(s,a,t.H))
return}s.bD(s,s.e3(a))},
wS(a,b){var s=null,r=b.h("bJ<0>"),q=new A.bJ(s,s,s,s,r)
q.N(a)
q.hv()
return new A.a4(q,r.h("a4<1>"))},
Ey(a){return new A.bN(A.bz(a,"stream",t.K))},
bG(a,b,c,d,e,f){return e?new A.cD(b,c,d,a,f.h("cD<0>")):new A.bJ(b,c,d,a,f.h("bJ<0>"))},
c2(a,b){var s=null
return a?new A.dt(s,s,b.h("dt<0>")):new A.fY(s,s,b.h("fY<0>"))},
kD(a){var s,r,q,p
if(a==null)return
try{a.$0()}catch(q){s=A.E(q)
r=A.M(q)
p=$.o
p.bg(p,s,r)}},
Bq(a,b,c,d,e,f){var s=$.o,r=e?1:0,q=c!=null?32:0,p=A.jH(s,b,f),o=A.jI(s,c),n=d==null?A.u2():d
return new A.cA(a,p,o,s.b3(s,n,t.H),s,r|q,f.h("cA<0>"))},
B7(a,b,c){var s=$.o,r=a.geN(),q=a.gdG()
return new A.fW(new A.l(s,t._),b.B(r,!1,a.geT(),q))},
B8(a){return new A.qm(a)},
jH(a,b,c){var s=b==null?A.Dl():b
return a.c0(a,s,t.H,c)},
jI(a,b){if(b==null)b=A.Dm()
if(t.r.b(b))return a.cV(a,b,t.z,t.K,t.l)
if(t.i6.b(b))return a.c0(a,b,t.z,t.K)
throw A.b(A.H(u.y,null))},
CV(a){},
CX(a,b){var s=$.o
s.bg(s,a,b)},
CW(){},
xg(a,b){var s=$.o,r=new A.ep(s,b.h("ep<0>"))
A.kJ(r.gi1())
if(a!=null)r.c=s.b3(s,a,t.H)
return r},
D3(a,b,c){var s,r,q,p
try{b.$1(a.$0())}catch(p){s=A.E(p)
r=A.M(p)
q=A.dw(s,r)
if(q!=null)c.$2(q.a,q.b)
else c.$2(s,r)}},
Ck(a,b,c){var s=a.u()
if(s!==$.cJ())s.J(new A.tC(b,c))
else b.ab(c)},
Cl(a,b){return new A.tB(a,b)},
Cm(a,b,c){var s=a.u()
if(s!==$.cJ())s.J(new A.tD(b,c))
else b.be(c)},
xM(a,b,c){var s=A.dw(b,c)
if(s!=null){b=s.a
c=s.b}a.aa(b,c)},
jk(a,b){var s=$.o
if(s===B.f)return s.hE(s,a,b)
return s.hE(s,a,s.e3(b))},
E6(a,b,c){return A.D4(a,null,b,c)},
D4(a,b,c,d){var s=$.o,r=s.hN(s,c,b)
return r.c3(r,a,d)},
B6(){return new A.dh(B.f)},
D2(a,b){A.D5(new A.tP(a,b))},
vG(a,b){if(B.f!==a)b=a.ax!=null?a.e3(b):a.iG(b,t.H)
A.y7(b)},
D1(a,b,c){var s,r,q,p,o,n,m,l,k,j,i,h,g=null
if(c!=null){s=t.X
s=A.uU(g,g,g,s,s)
s.a7(0,c)
r=new A.tv(B.f,s)}else r=g
if(b!=null){q=b.x
p=b.a
s=new A.dh(B.f)
o=q==null?g:new A.tu(B.f,q)
n=p==null?g:new A.tt(B.f,p)
m=o==null
l=m?a.y:o
k=n==null
j=k?a.ax:n
i=r==null
h=i?a.ay:r
h=s.a=new A.c7(a,s,a.c,a.d,a.e,a.f,a.r,a.w,a.x,l,a.z,a.Q,a.as,a.at,j,h)
if(!m)o.a=h
if(!k)n.a=h
if(!i)r.a=h
return h}s=new A.dh(B.f)
o=r==null
n=o?a.ay:r
n=s.a=new A.c7(a,s,a.c,a.d,a.e,a.f,a.r,a.w,a.x,a.y,a.z,a.Q,a.as,a.at,a.ax,n)
if(!o)r.a=n
return n},
qp:function qp(a){this.a=a},
qo:function qo(a,b,c){this.a=a
this.b=b
this.c=c},
qq:function qq(a){this.a=a},
qr:function qr(a){this.a=a},
te:function te(){this.b=null},
tf:function tf(a,b){this.a=a
this.b=b},
fX:function fX(a,b){this.a=a
this.b=!1
this.$ti=b},
ty:function ty(a){this.a=a},
tz:function tz(a){this.a=a},
u1:function u1(a){this.a=a},
tw:function tw(a,b){this.a=a
this.b=b},
tx:function tx(a,b){this.a=a
this.b=b},
jE:function jE(a,b){var _=this
_.a=a
_.b=!1
_.c=null
_.$ti=b},
qw:function qw(a,b){this.a=a
this.b=b},
qx:function qx(a,b){this.a=a
this.b=b},
qt:function qt(a){this.a=a},
qu:function qu(a,b){this.a=a
this.b=b},
qv:function qv(a,b,c){this.a=a
this.b=b
this.c=c},
qs:function qs(a){this.a=a},
ha:function ha(a,b){this.a=a
this.b=b},
kp:function kp(a){var _=this
_.a=a
_.e=_.d=_.c=_.b=null},
eE:function eE(a,b){this.a=a
this.$ti=b},
a2:function a2(a,b){this.a=a
this.b=b},
ao:function ao(a,b){this.a=a
this.$ti=b},
dj:function dj(a,b,c,d,e,f,g){var _=this
_.ay=0
_.CW=_.ch=null
_.w=a
_.a=b
_.b=c
_.c=d
_.d=e
_.e=f
_.r=_.f=null
_.$ti=g},
c9:function c9(){},
dt:function dt(a,b,c){var _=this
_.a=a
_.b=b
_.c=0
_.r=_.f=_.e=_.d=null
_.$ti=c},
tb:function tb(a,b){this.a=a
this.b=b},
td:function td(a,b,c){this.a=a
this.b=b
this.c=c},
tc:function tc(a){this.a=a},
fY:function fY(a,b,c){var _=this
_.a=a
_.b=b
_.c=0
_.r=_.f=_.e=_.d=null
_.$ti=c},
mN:function mN(a,b){this.a=a
this.b=b},
mQ:function mQ(a,b,c,d){var _=this
_.a=a
_.b=b
_.c=c
_.d=d},
mP:function mP(a,b,c,d,e,f){var _=this
_.a=a
_.b=b
_.c=c
_.d=d
_.e=e
_.f=f},
mG:function mG(a,b,c,d){var _=this
_.a=a
_.b=b
_.c=c
_.d=d},
jj:function jj(a,b){this.a=a
this.b=b},
mH:function mH(a,b,c){this.a=a
this.b=b
this.c=c},
mL:function mL(a,b,c){this.a=a
this.b=b
this.c=c},
dY:function dY(a,b){this.c=a
this.d=b},
bL:function bL(a,b){var _=this
_.a=a
_.c=_.b=null
_.$ti=b},
rg:function rg(a,b){this.a=a
this.b=b},
rh:function rh(a,b){this.a=a
this.b=b},
rf:function rf(a,b,c){this.a=a
this.b=b
this.c=c},
dk:function dk(){},
a9:function a9(a,b){this.a=a
this.$ti=b},
L:function L(a,b){this.a=a
this.$ti=b},
bg:function bg(a,b,c,d,e){var _=this
_.a=null
_.b=a
_.c=b
_.d=c
_.e=d
_.$ti=e},
l:function l(a,b){var _=this
_.a=0
_.b=a
_.c=null
_.$ti=b},
ri:function ri(a,b){this.a=a
this.b=b},
rn:function rn(a,b){this.a=a
this.b=b},
rm:function rm(a,b){this.a=a
this.b=b},
rk:function rk(a,b){this.a=a
this.b=b},
rj:function rj(a,b){this.a=a
this.b=b},
rq:function rq(a,b,c){this.a=a
this.b=b
this.c=c},
rr:function rr(a,b){this.a=a
this.b=b},
rs:function rs(a){this.a=a},
rp:function rp(a,b){this.a=a
this.b=b},
ro:function ro(a,b){this.a=a
this.b=b},
rt:function rt(a,b){this.a=a
this.b=b},
ru:function ru(a,b,c,d){var _=this
_.a=a
_.b=b
_.c=c
_.d=d},
rv:function rv(a,b,c){this.a=a
this.b=b
this.c=c},
rw:function rw(a,b){this.a=a
this.b=b},
jD:function jD(a){this.a=a
this.b=null},
B:function B(){},
ov:function ov(a,b,c){this.a=a
this.b=b
this.c=c},
ou:function ou(a,b,c,d){var _=this
_.a=a
_.b=b
_.c=c
_.d=d},
oA:function oA(a,b){this.a=a
this.b=b},
oB:function oB(a,b,c,d,e,f){var _=this
_.a=a
_.b=b
_.c=c
_.d=d
_.e=e
_.f=f},
oy:function oy(a,b,c,d){var _=this
_.a=a
_.b=b
_.c=c
_.d=d},
oz:function oz(a,b){this.a=a
this.b=b},
oC:function oC(a,b){this.a=a
this.b=b},
oD:function oD(a,b){this.a=a
this.b=b},
ow:function ow(a){this.a=a},
ox:function ox(a,b,c){this.a=a
this.b=b
this.c=c},
fH:function fH(){},
je:function je(){},
cB:function cB(){},
t5:function t5(a){this.a=a},
t4:function t4(a){this.a=a},
kq:function kq(){},
jF:function jF(){},
bJ:function bJ(a,b,c,d,e){var _=this
_.a=null
_.b=0
_.c=null
_.d=a
_.e=b
_.f=c
_.r=d
_.$ti=e},
cD:function cD(a,b,c,d,e){var _=this
_.a=null
_.b=0
_.c=null
_.d=a
_.e=b
_.f=c
_.r=d
_.$ti=e},
a4:function a4(a,b){this.a=a
this.$ti=b},
cA:function cA(a,b,c,d,e,f,g){var _=this
_.w=a
_.a=b
_.b=c
_.c=d
_.d=e
_.e=f
_.r=_.f=null
_.$ti=g},
fW:function fW(a,b){this.a=a
this.b=b},
qm:function qm(a){this.a=a},
ql:function ql(a){this.a=a},
km:function km(a,b,c){this.c=a
this.a=b
this.b=c},
av:function av(){},
qH:function qH(a,b,c){this.a=a
this.b=b
this.c=c},
qG:function qG(a){this.a=a},
eD:function eD(){},
jO:function jO(){},
bu:function bu(a){this.b=a
this.a=null},
eo:function eo(a,b){this.b=a
this.c=b
this.a=null},
r7:function r7(){},
ez:function ez(){this.a=0
this.c=this.b=null},
rU:function rU(a,b){this.a=a
this.b=b},
ep:function ep(a,b){var _=this
_.a=1
_.b=a
_.c=null
_.$ti=b},
bN:function bN(a){this.a=null
this.b=a
this.c=!1},
dn:function dn(a){this.$ti=a},
bw:function bw(a,b,c){this.a=a
this.b=b
this.$ti=c},
rS:function rS(a,b){this.a=a
this.b=b},
hd:function hd(a,b,c,d,e){var _=this
_.a=null
_.b=0
_.c=null
_.d=a
_.e=b
_.f=c
_.r=d
_.$ti=e},
tC:function tC(a,b){this.a=a
this.b=b},
tB:function tB(a,b){this.a=a
this.b=b},
tD:function tD(a,b){this.a=a
this.b=b},
b6:function b6(){},
et:function et(a,b,c,d,e,f,g){var _=this
_.w=a
_.x=null
_.a=b
_.b=c
_.c=d
_.d=e
_.e=f
_.r=_.f=null
_.$ti=g},
ce:function ce(a,b,c){this.b=a
this.a=b
this.$ti=c},
aK:function aK(a,b,c){this.b=a
this.a=b
this.$ti=c},
h6:function h6(a){this.a=a},
eB:function eB(a,b,c,d,e,f){var _=this
_.w=$
_.x=null
_.a=a
_.b=b
_.c=c
_.d=d
_.e=e
_.r=_.f=null
_.$ti=f},
c8:function c8(a,b,c){this.a=a
this.b=b
this.$ti=c},
kl:function kl(a){this.a=a},
tu:function tu(a,b){this.a=a
this.b=b},
tt:function tt(a,b){this.a=a
this.b=b},
tv:function tv(a,b){this.a=a
this.b=b},
c7:function c7(a,b,c,d,e,f,g,h,i,j,k,l,m,n,o,p){var _=this
_.a=a
_.b=b
_.c=c
_.d=d
_.e=e
_.f=f
_.r=g
_.w=h
_.x=i
_.y=j
_.z=k
_.Q=l
_.as=m
_.at=n
_.ax=o
_.ay=p},
qb:function qb(a,b,c){this.a=a
this.b=b
this.c=c},
qa:function qa(a,b){this.a=a
this.b=b},
qc:function qc(a,b,c){this.a=a
this.b=b
this.c=c},
dh:function dh(a){this.a=a},
tP:function tP(a,b){this.a=a
this.b=b},
q9:function q9(a,b,c,d,e,f,g,h,i,j,k,l,m){var _=this
_.a=a
_.b=b
_.c=c
_.d=d
_.e=e
_.f=f
_.r=g
_.w=h
_.x=i
_.y=j
_.z=k
_.Q=l
_.as=m},
uU(a,b,c,d,e){if(c==null)if(b==null){if(a==null)return new A.cb(d.h("@<0>").I(e).h("cb<1,2>"))
b=A.vK()}else{if(A.yh()===b&&A.yg()===a)return new A.dq(d.h("@<0>").I(e).h("dq<1,2>"))
if(a==null)a=A.vJ()}else{if(b==null)b=A.vK()
if(a==null)a=A.vJ()}return A.Br(a,b,c,d,e)},
xj(a,b){var s=a[b]
return s===a?null:s},
vm(a,b,c){if(c==null)a[b]=a
else a[b]=c},
vl(){var s=Object.create(null)
A.vm(s,"<non-identifier-key>",s)
delete s["<non-identifier-key>"]
return s},
Br(a,b,c,d,e){var s=c!=null?c:new A.r3(d)
return new A.h1(a,b,s,d.h("@<0>").I(e).h("h1<1,2>"))},
v1(a,b,c,d){if(b==null){if(a==null)return new A.aZ(c.h("@<0>").I(d).h("aZ<1,2>"))
b=A.vK()}else{if(A.yh()===b&&A.yg()===a)return new A.fm(c.h("@<0>").I(d).h("fm<1,2>"))
if(a==null)a=A.vJ()}return A.BE(a,b,null,c,d)},
bC(a,b,c){return A.DC(a,new A.aZ(b.h("@<0>").I(c).h("aZ<1,2>")))},
S(a,b){return new A.aZ(a.h("@<0>").I(b).h("aZ<1,2>"))},
BE(a,b,c,d,e){return new A.hc(a,b,new A.rQ(d),d.h("@<0>").I(e).h("hc<1,2>"))},
v2(a){return new A.cc(a.h("cc<0>"))},
bp(a){return new A.cc(a.h("cc<0>"))},
vo(){var s=Object.create(null)
s["<non-identifier-key>"]=s
delete s["<non-identifier-key>"]
return s},
BF(a,b,c){var s=new A.ew(a,b,c.h("ew<0>"))
s.c=a.e
return s},
Cp(a,b){return J.z(a,b)},
Cq(a){return J.U(a)},
A4(a){var s=new A.kf(a)
if(s.l())return s.gp()
return null},
wv(a,b,c){var s=A.v1(null,null,b,c)
a.ad(0,new A.nt(s,b,c))
return s},
Ac(a,b){var s,r,q=A.v2(b)
for(s=a.length,r=0;r<a.length;a.length===s||(0,A.a6)(a),++r)q.q(0,b.a(a[r]))
return q},
Ad(a,b){var s=A.v2(b)
s.a7(0,a)
return s},
Ae(a,b){var s=t.bP
return J.w0(s.a(a),s.a(b))},
ny(a){var s,r
if(A.vQ(a))return"{...}"
s=new A.Z("")
try{r={}
$.dx.push(a)
s.a+="{"
r.a=!0
a.ad(0,new A.nz(r,s))
s.a+="}"}finally{$.dx.pop()}r=s.a
return r.charCodeAt(0)==0?r:r},
nu(a){return new A.fp(A.b1(A.Af(null),null,!1,a.h("0?")),a.h("fp<0>"))},
Af(a){return 8},
cb:function cb(a){var _=this
_.a=0
_.e=_.d=_.c=_.b=null
_.$ti=a},
rx:function rx(a){this.a=a},
dq:function dq(a){var _=this
_.a=0
_.e=_.d=_.c=_.b=null
_.$ti=a},
h1:function h1(a,b,c,d){var _=this
_.f=a
_.r=b
_.w=c
_.a=0
_.e=_.d=_.c=_.b=null
_.$ti=d},
r3:function r3(a){this.a=a},
h8:function h8(a,b){this.a=a
this.$ti=b},
jU:function jU(a,b,c){var _=this
_.a=a
_.b=b
_.c=0
_.d=null
_.$ti=c},
hc:function hc(a,b,c,d){var _=this
_.w=a
_.x=b
_.y=c
_.a=0
_.f=_.e=_.d=_.c=_.b=null
_.r=0
_.$ti=d},
rQ:function rQ(a){this.a=a},
cc:function cc(a){var _=this
_.a=0
_.f=_.e=_.d=_.c=_.b=null
_.r=0
_.$ti=a},
rR:function rR(a){this.a=a
this.c=this.b=null},
ew:function ew(a,b,c){var _=this
_.a=a
_.b=b
_.d=_.c=null
_.$ti=c},
nt:function nt(a,b,c){this.a=a
this.b=b
this.c=c},
d0:function d0(a){var _=this
_.b=_.a=0
_.c=null
_.$ti=a},
k0:function k0(a,b,c,d){var _=this
_.a=a
_.b=b
_.c=null
_.d=c
_.e=!1
_.$ti=d},
aG:function aG(){},
y:function y(){},
F:function F(){},
nx:function nx(a){this.a=a},
nz:function nz(a,b){this.a=a
this.b=b},
kt:function kt(){},
fr:function fr(){},
de:function de(a,b){this.a=a
this.$ti=b},
fp:function fp(a,b){var _=this
_.a=a
_.d=_.c=_.b=0
_.$ti=b},
k1:function k1(a,b,c,d,e){var _=this
_.a=a
_.b=b
_.c=c
_.d=d
_.e=null
_.$ti=e},
cu:function cu(){},
hp:function hp(){},
hy:function hy(){},
y0(a,b){var s,r,q,p=null
try{p=JSON.parse(a)}catch(r){s=A.E(r)
q=A.ai(String(s),null,null)
throw A.b(q)}q=A.tE(p)
return q},
tE(a){var s
if(a==null)return null
if(typeof a!="object")return a
if(!Array.isArray(a))return new A.jY(a,Object.create(null))
for(s=0;s<a.length;++s)a[s]=A.tE(a[s])
return a},
C8(a,b,c){var s,r,q,p,o=c-b
if(o<=4096)s=$.yZ()
else s=new Uint8Array(o)
for(r=J.aa(a),q=0;q<o;++q){p=r.i(a,b+q)
if((p&255)!==p)p=255
s[q]=p}return s},
C7(a,b,c,d){var s=a?$.yY():$.yX()
if(s==null)return null
if(0===c&&d===b.length)return A.xJ(s,b)
return A.xJ(s,b.subarray(c,d))},
xJ(a,b){var s,r
try{s=a.decode(b)
return s}catch(r){}return null},
w5(a,b,c,d,e,f){if(B.b.aS(f,4)!==0)throw A.b(A.ai("Invalid base64 padding, padded length must be multiple of four, is "+f,a,c))
if(d+e!==f)throw A.b(A.ai("Invalid base64 padding, '=' not at the end",a,b))
if(e>2)throw A.b(A.ai("Invalid base64 padding, more than two '=' characters",a,b))},
Be(a,b,c,d,e,f,g,h){var s,r,q,p,o,n,m,l=h>>>2,k=3-(h&3)
for(s=J.aa(b),r=f.$flags|0,q=c,p=0;q<d;++q){o=s.i(b,q)
p=(p|o)>>>0
l=(l<<8|o)&16777215;--k
if(k===0){n=g+1
r&2&&A.A(f)
f[g]=a.charCodeAt(l>>>18&63)
g=n+1
f[n]=a.charCodeAt(l>>>12&63)
n=g+1
f[g]=a.charCodeAt(l>>>6&63)
g=n+1
f[n]=a.charCodeAt(l&63)
l=0
k=3}}if(p>=0&&p<=255){if(e&&k<3){n=g+1
m=n+1
if(3-k===1){r&2&&A.A(f)
f[g]=a.charCodeAt(l>>>2&63)
f[n]=a.charCodeAt(l<<4&63)
f[m]=61
f[m+1]=61}else{r&2&&A.A(f)
f[g]=a.charCodeAt(l>>>10&63)
f[n]=a.charCodeAt(l>>>4&63)
f[m]=a.charCodeAt(l<<2&63)
f[m+1]=61}return 0}return(l<<2|3-k)>>>0}for(q=c;q<d;){o=s.i(b,q)
if(o<0||o>255)break;++q}throw A.b(A.aW(b,"Not a byte value at index "+q+": 0x"+B.b.oB(s.i(b,q),16),null))},
wh(a){return B.bx.i(0,a.toLowerCase())},
ws(a,b,c){return new A.fn(a,b)},
Cr(a){return a.es()},
Bz(a,b){return new A.rL(a,[],A.Dt())},
BA(a,b,c){var s,r=new A.Z("")
A.xm(a,r,b,c)
s=r.a
return s.charCodeAt(0)==0?s:s},
xm(a,b,c,d){var s=A.Bz(b,c)
s.ey(a)},
BB(a,b,c){var s,r,q
for(s=J.aa(a),r=b,q=0;r<c;++r)q=(q|s.i(a,r))>>>0
if(q>=0&&q<=255)return
A.BC(a,b,c)},
BC(a,b,c){var s,r,q
for(s=J.aa(a),r=b;r<c;++r){q=s.i(a,r)
if(q<0||q>255)throw A.b(A.ai("Source contains non-Latin-1 characters.",a,r))}},
BD(a){return new A.ev(a,new A.ds(a))},
xK(a){switch(a){case 65:return"Missing extension byte"
case 67:return"Unexpected extension byte"
case 69:return"Invalid UTF-8 byte"
case 71:return"Overlong encoding"
case 73:return"Out of unicode range"
case 75:return"Encoded surrogate"
case 77:return"Unfinished UTF-8 octet sequence"
default:return""}},
jY:function jY(a,b){this.a=a
this.b=b
this.c=null},
jZ:function jZ(a){this.a=a},
rJ:function rJ(a,b,c){this.b=a
this.c=b
this.a=c},
tp:function tp(){},
to:function to(){},
hO:function hO(){},
ks:function ks(){},
hQ:function hQ(a){this.a=a},
th:function th(a,b){this.a=a
this.b=b},
kr:function kr(){},
hP:function hP(a,b){this.a=a
this.b=b},
ra:function ra(a){this.a=a},
rX:function rX(a){this.a=a},
l6:function l6(){},
hU:function hU(){},
qy:function qy(){},
qF:function qF(a){this.c=null
this.a=0
this.b=a},
qz:function qz(){},
qn:function qn(a,b){this.a=a
this.b=b},
ln:function ln(){},
jJ:function jJ(a){this.a=a},
jK:function jK(a,b){this.a=a
this.b=b
this.c=0},
i4:function i4(){},
dl:function dl(a,b){this.a=a
this.b=b},
i5:function i5(){},
af:function af(){},
lU:function lU(a){this.a=a},
cW:function cW(){},
mz:function mz(){},
mA:function mA(){},
fn:function fn(a,b){this.a=a
this.b=b},
iw:function iw(a,b){this.a=a
this.b=b},
nq:function nq(){},
iy:function iy(a){this.b=a},
rK:function rK(a,b,c){var _=this
_.a=a
_.b=b
_.c=c
_.d=!1},
ix:function ix(a){this.a=a},
rM:function rM(){},
rN:function rN(a,b){this.a=a
this.b=b},
rL:function rL(a,b,c){this.c=a
this.a=b
this.b=c},
iz:function iz(){},
iB:function iB(a){this.a=a},
iA:function iA(a,b){this.a=a
this.b=b},
k_:function k_(a){this.a=a},
rO:function rO(a){this.a=a},
nr:function nr(){},
rP:function rP(){},
ev:function ev(a,b){var _=this
_.e=a
_.a=b
_.c=_.b=null
_.d=!1},
jg:function jg(){},
ta:function ta(a,b){this.a=a
this.b=b},
hs:function hs(){},
ds:function ds(a){this.a=a},
kv:function kv(a,b,c){this.a=a
this.b=b
this.c=c},
jt:function jt(){},
jv:function jv(){},
kw:function kw(a){this.b=this.a=0
this.c=a},
tq:function tq(a,b){var _=this
_.d=a
_.b=_.a=0
_.c=b},
ju:function ju(a){this.a=a},
cF:function cF(a){this.a=a
this.b=16
this.c=0},
kx:function kx(){},
Bi(a,b){var s,r,q=$.cg(),p=a.length,o=4-p%4
if(o===4)o=0
for(s=0,r=0;r<p;++r){s=s*10+a.charCodeAt(r)-48;++o
if(o===4){q=q.aL(0,$.vX()).dw(0,A.qA(s))
s=0
o=0}}if(b)return q.by(0)
return q},
x7(a){if(48<=a&&a<=57)return a-48
return(a|32)-97+10},
Bj(a,b,c){var s,r,q,p,o,n,m,l=a.length,k=l-b,j=B.ab.mG(k/4),i=new Uint16Array(j),h=j-1,g=k-h*4
for(s=b,r=0,q=0;q<g;++q,s=p){p=s+1
o=A.x7(a.charCodeAt(s))
if(o>=16)return null
r=r*16+o}n=h-1
i[h]=r
for(;s<l;n=m){for(r=0,q=0;q<4;++q,s=p){p=s+1
o=A.x7(a.charCodeAt(s))
if(o>=16)return null
r=r*16+o}m=n-1
i[n]=r}if(j===1&&i[0]===0)return $.cg()
l=A.bf(j,i)
return new A.az(l===0?!1:c,i,l)},
Bl(a,b){var s,r,q,p,o
if(a==="")return null
s=$.yV().iY(a)
if(s==null)return null
r=s.b
q=r[1]==="-"
p=r[4]
o=r[3]
if(p!=null)return A.Bi(p,q)
if(o!=null)return A.Bj(o,2,q)
return null},
bf(a,b){for(;;){if(!(a>0&&b[a-1]===0))break;--a}return a},
vj(a,b,c,d){var s,r=new Uint16Array(d),q=c-b
for(s=0;s<q;++s)r[s]=a[b+s]
return r},
qA(a){var s,r,q,p,o=a<0
if(o){if(a===-9223372036854776e3){s=new Uint16Array(4)
s[3]=32768
r=A.bf(4,s)
return new A.az(r!==0,s,r)}a=-a}if(a<65536){s=new Uint16Array(1)
s[0]=a
r=A.bf(1,s)
return new A.az(r===0?!1:o,s,r)}if(a<=4294967295){s=new Uint16Array(2)
s[0]=a&65535
s[1]=B.b.a2(a,16)
r=A.bf(2,s)
return new A.az(r===0?!1:o,s,r)}r=B.b.U(B.b.giI(a)-1,16)+1
s=new Uint16Array(r)
for(q=0;a!==0;q=p){p=q+1
s[q]=a&65535
a=B.b.U(a,65536)}r=A.bf(r,s)
return new A.az(r===0?!1:o,s,r)},
vk(a,b,c,d){var s,r,q
if(b===0)return 0
if(c===0&&d===a)return b
for(s=b-1,r=d.$flags|0;s>=0;--s){q=a[s]
r&2&&A.A(d)
d[s+c]=q}for(s=c-1;s>=0;--s){r&2&&A.A(d)
d[s]=0}return b+c},
Bh(a,b,c,d){var s,r,q,p,o,n=B.b.U(c,16),m=B.b.aS(c,16),l=16-m,k=B.b.cJ(1,l)-1
for(s=b-1,r=d.$flags|0,q=0;s>=0;--s){p=a[s]
o=B.b.cK(p,l)
r&2&&A.A(d)
d[s+n+1]=(o|q)>>>0
q=B.b.cJ((p&k)>>>0,m)}r&2&&A.A(d)
d[n]=q},
x8(a,b,c,d){var s,r,q,p,o=B.b.U(c,16)
if(B.b.aS(c,16)===0)return A.vk(a,b,o,d)
s=b+o+1
A.Bh(a,b,c,d)
for(r=d.$flags|0,q=o;--q,q>=0;){r&2&&A.A(d)
d[q]=0}p=s-1
return d[p]===0?p:s},
Bk(a,b,c,d){var s,r,q,p,o=B.b.U(c,16),n=B.b.aS(c,16),m=16-n,l=B.b.cJ(1,n)-1,k=B.b.cK(a[o],n),j=b-o-1
for(s=d.$flags|0,r=0;r<j;++r){q=a[r+o+1]
p=B.b.cJ((q&l)>>>0,m)
s&2&&A.A(d)
d[r]=(p|k)>>>0
k=B.b.cK(q,n)}s&2&&A.A(d)
d[j]=k},
qB(a,b,c,d){var s,r=b-d
if(r===0)for(s=b-1;s>=0;--s){r=a[s]-c[s]
if(r!==0)return r}return r},
Bf(a,b,c,d,e){var s,r,q
for(s=e.$flags|0,r=0,q=0;q<d;++q){r+=a[q]+c[q]
s&2&&A.A(e)
e[q]=r&65535
r=B.b.a2(r,16)}for(q=d;q<b;++q){r+=a[q]
s&2&&A.A(e)
e[q]=r&65535
r=B.b.a2(r,16)}s&2&&A.A(e)
e[b]=r},
jG(a,b,c,d,e){var s,r,q
for(s=e.$flags|0,r=0,q=0;q<d;++q){r+=a[q]-c[q]
s&2&&A.A(e)
e[q]=r&65535
r=0-(B.b.a2(r,16)&1)}for(q=d;q<b;++q){r+=a[q]
s&2&&A.A(e)
e[q]=r&65535
r=0-(B.b.a2(r,16)&1)}},
xd(a,b,c,d,e,f){var s,r,q,p,o,n
if(a===0)return
for(s=d.$flags|0,r=0;--f,f>=0;e=o,c=q){q=c+1
p=a*b[c]+d[e]+r
o=e+1
s&2&&A.A(d)
d[e]=p&65535
r=B.b.U(p,65536)}for(;r!==0;e=o){n=d[e]+r
o=e+1
s&2&&A.A(d)
d[e]=n&65535
r=B.b.U(n,65536)}},
Bg(a,b,c){var s,r=b[c]
if(r===a)return 65535
s=B.b.ky((r<<16|b[c-1])>>>0,a)
if(s>65535)return 65535
return s},
DI(a){return A.kI(a)},
zT(a){var s=!0
s=typeof a=="string"
if(s)A.wj(a)},
wj(a){throw A.b(A.aW(a,"object","Expandos are not allowed on strings, numbers, bools, records or null"))},
jS(a,b){var s=$.yW()
s=s==null?null:new s(A.dz(A.Ei(a,b),1))
return new A.jR(s,b.h("jR<0>"))},
ym(a){var s=A.v4(a,null)
if(s!=null)return s
throw A.b(A.ai(a,null,null))},
zR(a,b){a=A.al(a,new Error())
a.stack=b.j(0)
throw a},
b1(a,b,c,d){var s,r=c?J.uX(a,d):J.uW(a,d)
if(a!==0&&b!=null)for(s=0;s<r.length;++s)r[s]=b
return r},
Ah(a,b,c){var s,r=A.u([],c.h("w<0>"))
for(s=J.a0(a);s.l();)r.push(s.gp())
r.$flags=1
return r},
an(a,b){var s,r
if(Array.isArray(a))return A.u(a.slice(0),b.h("w<0>"))
s=A.u([],b.h("w<0>"))
for(r=J.a0(a);r.l();)s.push(r.gp())
return s},
nv(a,b){var s=A.Ah(a,!1,b)
s.$flags=3
return s},
bH(a,b,c){var s,r,q,p,o
A.aH(b,"start")
s=c==null
r=!s
if(r){q=c-b
if(q<0)throw A.b(A.ab(c,b,null,"end",null))
if(q===0)return""}if(Array.isArray(a)){p=a
o=p.length
if(s)c=o
return A.wL(b>0||c<o?p.slice(b,c):p)}if(t.Z.b(a))return A.AO(a,b,c)
if(r)a=J.w4(a,c)
if(b>0)a=J.kS(a,b)
s=A.an(a,t.S)
return A.wL(s)},
AO(a,b,c){var s=a.length
if(b>=s)return""
return A.Av(a,b,c==null||c>s?s:c)},
at(a,b){return new A.fl(a,A.uZ(a,!1,b,!1,!1,""))},
DH(a,b){return a==null?b==null:a===b},
v8(a,b,c){var s=J.a0(b)
if(!s.l())return a
if(c.length===0){do a+=A.q(s.gp())
while(s.l())}else{a+=A.q(s.gp())
while(s.l())a=a+c+A.q(s.gp())}return a},
vc(){var s,r,q=A.Aq()
if(q==null)throw A.b(A.Q("'Uri.base' is not supported"))
s=$.x5
if(s!=null&&q===$.x4)return s
r=A.df(q)
$.x5=r
$.x4=q
return r},
e7(){return A.M(new Error())},
mv(a){var s=B.b.aS(a,1000),r=B.b.U(a-s,1000)
if(r<-864e13||r>864e13)A.r(A.ab(r,-864e13,864e13,"millisecondsSinceEpoch",null))
if(r===864e13&&s!==0)A.r(A.aW(s,"microsecond","Time including microseconds is outside valid range"))
return new A.bR(r,s,!1)},
zM(a){var s=Math.abs(a),r=a<0?"-":""
if(s>=1000)return""+a
if(s>=100)return r+"0"+s
if(s>=10)return r+"00"+s
return r+"000"+s},
wg(a){if(a>=100)return""+a
if(a>=10)return"0"+a
return"00"+a},
ib(a){if(a>=10)return""+a
return"0"+a},
my(a,b){return new A.bS(a+1000*b)},
mB(a,b){var s,r,q
for(s=a.length,r=0;r<s;++r){q=a[r]
if(q.b===b)return q}throw A.b(A.aW(b,"name","No enum value with that name"))},
ie(a){if(typeof a=="number"||A.kC(a)||a==null)return J.bb(a)
if(typeof a=="string")return JSON.stringify(a)
return A.wK(a)},
ig(a,b){A.bz(a,"error",t.K)
A.bz(b,"stackTrace",t.l)
A.zR(a,b)},
hS(a){return new A.hR(a)},
H(a,b){return new A.a1(!1,null,b,a)},
aW(a,b,c){return new A.a1(!0,a,b,c)},
hN(a,b){return a},
ay(a){var s=null
return new A.e0(s,s,!1,s,s,a)},
nW(a,b){return new A.e0(null,null,!0,a,b,"Value not in range")},
ab(a,b,c,d,e){return new A.e0(b,c,!0,a,d,"Invalid value")},
wM(a,b,c,d){if(a<b||a>c)throw A.b(A.ab(a,b,c,d,null))
return a},
aN(a,b,c){if(0>a||a>c)throw A.b(A.ab(a,0,c,"start",null))
if(b!=null){if(a>b||b>c)throw A.b(A.ab(b,a,c,"end",null))
return b}return c},
aH(a,b){if(a<0)throw A.b(A.ab(a,0,null,b,null))
return a},
wo(a,b){var s=b.b
return new A.fi(s,!0,a,null,"Index out of range")},
ip(a,b,c,d,e){return new A.fi(b,!0,a,e,"Index out of range")},
A1(a,b,c,d,e){if(0>a||a>=b)throw A.b(A.ip(a,b,c,d,e==null?"index":e))
return a},
Q(a){return new A.fO(a)},
vb(a){return new A.jl(a)},
C(a){return new A.aU(a)},
am(a){return new A.i6(a)},
wi(a){return new A.jQ(a)},
ai(a,b,c){return new A.aS(a,b,c)},
A5(a,b,c){var s,r
if(A.vQ(a)){if(b==="("&&c===")")return"(...)"
return b+"..."+c}s=A.u([],t.s)
$.dx.push(a)
try{A.CO(a,s)}finally{$.dx.pop()}r=A.v8(b,s,", ")+c
return r.charCodeAt(0)==0?r:r},
nn(a,b,c){var s,r
if(A.vQ(a))return b+"..."+c
s=new A.Z(b)
$.dx.push(a)
try{r=s
r.a=A.v8(r.a,a,", ")}finally{$.dx.pop()}s.a+=c
r=s.a
return r.charCodeAt(0)==0?r:r},
CO(a,b){var s,r,q,p,o,n,m,l=a.gA(a),k=0,j=0
for(;;){if(!(k<80||j<3))break
if(!l.l())return
s=A.q(l.gp())
b.push(s)
k+=s.length+2;++j}if(!l.l()){if(j<=5)return
r=b.pop()
q=b.pop()}else{p=l.gp();++j
if(!l.l()){if(j<=4){b.push(A.q(p))
return}r=A.q(p)
q=b.pop()
k+=r.length+2}else{o=l.gp();++j
for(;l.l();p=o,o=n){n=l.gp();++j
if(j>100){for(;;){if(!(k>75&&j>3))break
k-=b.pop().length+2;--j}b.push("...")
return}}q=A.q(p)
r=A.q(o)
k+=r.length+q.length+4}}if(j>b.length+2){k+=5
m="..."}else m=null
for(;;){if(!(k>80&&b.length>3))break
k-=b.pop().length+2
if(m==null){k+=5
m="..."}}if(m!=null)b.push(m)
b.push(q)
b.push(r)},
wy(a,b,c,d,e){return new A.cP(a,b.h("@<0>").I(c).I(d).I(e).h("cP<1,2,3,4>"))},
c_(a,b,c,d,e,f){var s
if(B.d===c)return A.wX(J.U(a),J.U(b),$.eT())
if(B.d===d){s=J.U(a)
b=J.U(b)
c=J.U(c)
return A.fL(A.au(A.au(A.au($.eT(),s),b),c))}if(B.d===e){s=J.U(a)
b=J.U(b)
c=J.U(c)
d=J.U(d)
return A.fL(A.au(A.au(A.au(A.au($.eT(),s),b),c),d))}if(B.d===f){s=J.U(a)
b=J.U(b)
c=J.U(c)
d=J.U(d)
e=J.U(e)
return A.fL(A.au(A.au(A.au(A.au(A.au($.eT(),s),b),c),d),e))}s=J.U(a)
b=J.U(b)
c=J.U(c)
d=J.U(d)
e=J.U(e)
f=J.U(f)
f=A.fL(A.au(A.au(A.au(A.au(A.au(A.au($.eT(),s),b),c),d),e),f))
return f},
Ao(a){var s,r,q=$.eT()
for(s=a.length,r=0;r<a.length;a.length===s||(0,A.a6)(a),++r)q=A.au(q,J.U(a[r]))
return A.fL(q)},
Ap(a){var s,r,q,p,o
for(s=a.gA(a),r=0,q=0;s.l();){p=J.U(s.gp())
o=((p^p>>>16)>>>0)*569420461>>>0
o=((o^o>>>15)>>>0)*3545902487>>>0
r=r+((o^o>>>15)>>>0)&1073741823;++q}return A.wX(r,q,0)},
uA(a){var s=A.q(a),r=$.CY
if(r==null)A.E1(s)
else r.$1(s)},
df(a5){var s,r,q,p,o,n,m,l,k,j,i,h,g,f,e,d,c,b,a,a0,a1,a2,a3=null,a4=a5.length
if(a4>=5){s=((a5.charCodeAt(4)^58)*3|a5.charCodeAt(0)^100|a5.charCodeAt(1)^97|a5.charCodeAt(2)^116|a5.charCodeAt(3)^97)>>>0
if(s===0)return A.x3(a4<a4?B.a.t(a5,0,a4):a5,5,a3).gju()
else if(s===32)return A.x3(B.a.t(a5,5,a4),0,a3).gju()}r=A.b1(8,0,!1,t.S)
r[0]=0
r[1]=-1
r[2]=-1
r[7]=-1
r[3]=0
r[4]=0
r[5]=a4
r[6]=a4
if(A.y6(a5,0,a4,0,r)>=14)r[7]=a4
q=r[1]
if(q>=0)if(A.y6(a5,0,q,20,r)===20)r[7]=q
p=r[2]+1
o=r[3]
n=r[4]
m=r[5]
l=r[6]
if(l<m)m=l
if(n<p)n=m
else if(n<=q)n=q+1
if(o<p)o=n
k=r[7]<0
j=a3
if(k){k=!1
if(!(p>q+3)){i=o>0
if(!(i&&o+1===n)){if(!B.a.S(a5,"\\",n))if(p>0)h=B.a.S(a5,"\\",p-1)||B.a.S(a5,"\\",p-2)
else h=!1
else h=!0
if(!h){if(!(m<a4&&m===n+2&&B.a.S(a5,"..",n)))h=m>n+2&&B.a.S(a5,"/..",m-3)
else h=!0
if(!h)if(q===4){if(B.a.S(a5,"file",0)){if(p<=0){if(!B.a.S(a5,"/",n)){g="file:///"
s=3}else{g="file://"
s=2}a5=g+B.a.t(a5,n,a4)
m+=s
l+=s
a4=a5.length
p=7
o=7
n=7}else if(n===m){++l
f=m+1
a5=B.a.c9(a5,n,m,"/");++a4
m=f}j="file"}else if(B.a.S(a5,"http",0)){if(i&&o+3===n&&B.a.S(a5,"80",o+1)){l-=3
e=n-3
m-=3
a5=B.a.c9(a5,o,n,"")
a4-=3
n=e}j="http"}}else if(q===5&&B.a.S(a5,"https",0)){if(i&&o+4===n&&B.a.S(a5,"443",o+1)){l-=4
e=n-4
m-=4
a5=B.a.c9(a5,o,n,"")
a4-=3
n=e}j="https"}k=!h}}}}if(k)return new A.bh(a4<a5.length?B.a.t(a5,0,a4):a5,q,p,o,n,m,l,j)
if(j==null)if(q>0)j=A.vs(a5,0,q)
else{if(q===0)A.eG(a5,0,"Invalid empty scheme")
j=""}d=a3
if(p>0){c=q+3
b=c<p?A.xF(a5,c,p-1):""
a=A.xC(a5,p,o,!1)
i=o+1
if(i<n){a0=A.v4(B.a.t(a5,i,n),a3)
d=A.tn(a0==null?A.r(A.ai("Invalid port",a5,i)):a0,j)}}else{a=a3
b=""}a1=A.xD(a5,n,m,a3,j,a!=null)
a2=m<l?A.xE(a5,m+1,l,a3):a3
return A.hA(j,b,a,d,a1,a2,l<a4?A.xB(a5,l+1,a4):a3)},
B1(a){return A.vv(a,0,a.length,B.l,!1)},
js(a,b,c){throw A.b(A.ai("Illegal IPv4 address, "+a,b,c))},
AZ(a,b,c,d,e){var s,r,q,p,o,n,m,l,k="invalid character"
for(s=d.$flags|0,r=b,q=r,p=0,o=0;;){n=q>=c?0:a.charCodeAt(q)
m=n^48
if(m<=9){if(o!==0||q===r){o=o*10+m
if(o<=255){++q
continue}A.js("each part must be in the range 0..255",a,r)}A.js("parts must not have leading zeros",a,r)}if(q===r){if(q===c)break
A.js(k,a,q)}l=p+1
s&2&&A.A(d)
d[e+p]=o
if(n===46){if(l<4){++q
p=l
r=q
o=0
continue}break}if(q===c){if(l===4)return
break}A.js(k,a,q)
p=l}A.js("IPv4 address should contain exactly 4 parts",a,q)},
B_(a,b,c){var s
if(b===c)throw A.b(A.ai("Empty IP address",a,b))
if(a.charCodeAt(b)===118){s=A.B0(a,b,c)
if(s!=null)throw A.b(s)
return!1}A.x6(a,b,c)
return!0},
B0(a,b,c){var s,r,q,p,o="Missing hex-digit in IPvFuture address";++b
for(s=b;;s=r){if(s<c){r=s+1
q=a.charCodeAt(s)
if((q^48)<=9)continue
p=q|32
if(p>=97&&p<=102)continue
if(q===46){if(r-1===b)return new A.aS(o,a,r)
s=r
break}return new A.aS("Unexpected character",a,r-1)}if(s-1===b)return new A.aS(o,a,s)
return new A.aS("Missing '.' in IPvFuture address",a,s)}if(s===c)return new A.aS("Missing address in IPvFuture address, host, cursor",null,null)
for(;;){if((u.S.charCodeAt(a.charCodeAt(s))&16)!==0){++s
if(s<c)continue
return null}return new A.aS("Invalid IPvFuture address character",a,s)}},
x6(a0,a1,a2){var s,r,q,p,o,n,m,l,k,j,i,h,g,f,e,d,c,b="an address must contain at most 8 parts",a=new A.pt(a0)
if(a2-a1<2)a.$2("address is too short",null)
s=new Uint8Array(16)
r=-1
q=0
if(a0.charCodeAt(a1)===58)if(a0.charCodeAt(a1+1)===58){p=a1+2
o=p
r=0
q=1}else{a.$2("invalid start colon",a1)
p=a1
o=p}else{p=a1
o=p}for(n=0,m=!0;;){l=p>=a2?0:a0.charCodeAt(p)
A:{k=l^48
if(k<=9)j=k
else{i=l|32
if(i>=97&&i<=102)j=i-87
else break A
m=!1}if(p<o+4){n=n*16+j;++p
continue}a.$2("an IPv6 part can contain a maximum of 4 hex digits",o)}if(p>o){if(l===46){if(m){if(q<=6){A.AZ(a0,o,a2,s,q*2)
q+=2
p=a2
break}a.$2(b,o)}break}h=q*2
s[h]=B.b.a2(n,8)
s[h+1]=n&255;++q
if(l===58){if(q<8){++p
o=p
n=0
m=!0
continue}a.$2(b,p)}break}if(l===58){if(r<0){g=q+1;++p
r=q
q=g
o=p
continue}a.$2("only one wildcard `::` is allowed",p)}if(r!==q-1)a.$2("missing part",p)
break}if(p<a2)a.$2("invalid character",p)
if(q<8){if(r<0)a.$2("an address without a wildcard must contain exactly 8 parts",a2)
f=r+1
e=q-f
if(e>0){d=f*2
c=16-e*2
B.e.R(s,c,16,s,d)
B.e.fG(s,d,c,0)}}return s},
hA(a,b,c,d,e,f,g){return new A.hz(a,b,c,d,e,f,g)},
xy(a){if(a==="http")return 80
if(a==="https")return 443
return 0},
eG(a,b,c){throw A.b(A.ai(c,a,b))},
C1(a,b){var s,r,q
for(s=a.length,r=0;r<s;++r){q=a[r]
if(B.a.W(q,"/")){s=A.Q("Illegal path character "+q)
throw A.b(s)}}},
tn(a,b){if(a!=null&&a===A.xy(b))return null
return a},
xC(a,b,c,d){var s,r,q,p,o,n,m,l
if(a==null)return null
if(b===c)return""
if(a.charCodeAt(b)===91){s=c-1
if(a.charCodeAt(s)!==93)A.eG(a,b,"Missing end `]` to match `[` in host")
r=b+1
q=""
if(a.charCodeAt(r)!==118){p=A.C2(a,r,s)
if(p<s){o=p+1
q=A.xI(a,B.a.S(a,"25",o)?p+3:o,s,"%25")}s=p}n=A.B_(a,r,s)
m=B.a.t(a,r,s)
return"["+(n?m.toLowerCase():m)+q+"]"}for(l=b;l<c;++l)if(a.charCodeAt(l)===58){s=B.a.bn(a,"%",b)
s=s>=b&&s<c?s:c
if(s<c){o=s+1
q=A.xI(a,B.a.S(a,"25",o)?s+3:o,c,"%25")}else q=""
A.x6(a,b,s)
return"["+B.a.t(a,b,s)+q+"]"}return A.C5(a,b,c)},
C2(a,b,c){var s=B.a.bn(a,"%",b)
return s>=b&&s<c?s:c},
xI(a,b,c,d){var s,r,q,p,o,n,m,l,k,j,i=d!==""?new A.Z(d):null
for(s=b,r=s,q=!0;s<c;){p=a.charCodeAt(s)
if(p===37){o=A.vt(a,s,!0)
n=o==null
if(n&&q){s+=3
continue}if(i==null)i=new A.Z("")
m=i.a+=B.a.t(a,r,s)
if(n)o=B.a.t(a,s,s+3)
else if(o==="%")A.eG(a,s,"ZoneID should not contain % anymore")
i.a=m+o
s+=3
r=s
q=!0}else if(p<127&&(u.S.charCodeAt(p)&1)!==0){if(q&&65<=p&&90>=p){if(i==null)i=new A.Z("")
if(r<s){i.a+=B.a.t(a,r,s)
r=s}q=!1}++s}else{l=1
if((p&64512)===55296&&s+1<c){k=a.charCodeAt(s+1)
if((k&64512)===56320){p=65536+((p&1023)<<10)+(k&1023)
l=2}}j=B.a.t(a,r,s)
if(i==null){i=new A.Z("")
n=i}else n=i
n.a+=j
m=A.vr(p)
n.a+=m
s+=l
r=s}}if(i==null)return B.a.t(a,b,c)
if(r<c){j=B.a.t(a,r,c)
i.a+=j}n=i.a
return n.charCodeAt(0)==0?n:n},
C5(a,b,c){var s,r,q,p,o,n,m,l,k,j,i,h=u.S
for(s=b,r=s,q=null,p=!0;s<c;){o=a.charCodeAt(s)
if(o===37){n=A.vt(a,s,!0)
m=n==null
if(m&&p){s+=3
continue}if(q==null)q=new A.Z("")
l=B.a.t(a,r,s)
if(!p)l=l.toLowerCase()
k=q.a+=l
j=3
if(m)n=B.a.t(a,s,s+3)
else if(n==="%"){n="%25"
j=1}q.a=k+n
s+=j
r=s
p=!0}else if(o<127&&(h.charCodeAt(o)&32)!==0){if(p&&65<=o&&90>=o){if(q==null)q=new A.Z("")
if(r<s){q.a+=B.a.t(a,r,s)
r=s}p=!1}++s}else if(o<=93&&(h.charCodeAt(o)&1024)!==0)A.eG(a,s,"Invalid character")
else{j=1
if((o&64512)===55296&&s+1<c){i=a.charCodeAt(s+1)
if((i&64512)===56320){o=65536+((o&1023)<<10)+(i&1023)
j=2}}l=B.a.t(a,r,s)
if(!p)l=l.toLowerCase()
if(q==null){q=new A.Z("")
m=q}else m=q
m.a+=l
k=A.vr(o)
m.a+=k
s+=j
r=s}}if(q==null)return B.a.t(a,b,c)
if(r<c){l=B.a.t(a,r,c)
if(!p)l=l.toLowerCase()
q.a+=l}m=q.a
return m.charCodeAt(0)==0?m:m},
vs(a,b,c){var s,r,q
if(b===c)return""
if(!A.xA(a.charCodeAt(b)))A.eG(a,b,"Scheme not starting with alphabetic character")
for(s=b,r=!1;s<c;++s){q=a.charCodeAt(s)
if(!(q<128&&(u.S.charCodeAt(q)&8)!==0))A.eG(a,s,"Illegal scheme character")
if(65<=q&&q<=90)r=!0}a=B.a.t(a,b,c)
return A.C0(r?a.toLowerCase():a)},
C0(a){if(a==="http")return"http"
if(a==="file")return"file"
if(a==="https")return"https"
if(a==="package")return"package"
return a},
xF(a,b,c){if(a==null)return""
return A.hB(a,b,c,16,!1,!1)},
xD(a,b,c,d,e,f){var s,r=e==="file",q=r||f
if(a==null)return r?"/":""
else s=A.hB(a,b,c,128,!0,!0)
if(s.length===0){if(r)return"/"}else if(q&&!B.a.K(s,"/"))s="/"+s
return A.C4(s,e,f)},
C4(a,b,c){var s=b.length===0
if(s&&!c&&!B.a.K(a,"/")&&!B.a.K(a,"\\"))return A.vu(a,!s||c)
return A.dv(a)},
xE(a,b,c,d){if(a!=null)return A.hB(a,b,c,256,!0,!1)
return null},
xB(a,b,c){if(a==null)return null
return A.hB(a,b,c,256,!0,!1)},
vt(a,b,c){var s,r,q,p,o,n=b+2
if(n>=a.length)return"%"
s=a.charCodeAt(b+1)
r=a.charCodeAt(n)
q=A.uf(s)
p=A.uf(r)
if(q<0||p<0)return"%"
o=q*16+p
if(o<127&&(u.S.charCodeAt(o)&1)!==0)return A.aQ(c&&65<=o&&90>=o?(o|32)>>>0:o)
if(s>=97||r>=97)return B.a.t(a,b,b+3).toUpperCase()
return null},
vr(a){var s,r,q,p,o,n="0123456789ABCDEF"
if(a<=127){s=new Uint8Array(3)
s[0]=37
s[1]=n.charCodeAt(a>>>4)
s[2]=n.charCodeAt(a&15)}else{if(a>2047)if(a>65535){r=240
q=4}else{r=224
q=3}else{r=192
q=2}s=new Uint8Array(3*q)
for(p=0;--q,q>=0;r=128){o=B.b.mb(a,6*q)&63|r
s[p]=37
s[p+1]=n.charCodeAt(o>>>4)
s[p+2]=n.charCodeAt(o&15)
p+=3}}return A.bH(s,0,null)},
hB(a,b,c,d,e,f){var s=A.xH(a,b,c,d,e,f)
return s==null?B.a.t(a,b,c):s},
xH(a,b,c,d,e,f){var s,r,q,p,o,n,m,l,k,j=null,i=u.S
for(s=!e,r=b,q=r,p=j;r<c;){o=a.charCodeAt(r)
if(o<127&&(i.charCodeAt(o)&d)!==0)++r
else{n=1
if(o===37){m=A.vt(a,r,!1)
if(m==null){r+=3
continue}if("%"===m)m="%25"
else n=3}else if(o===92&&f)m="/"
else if(s&&o<=93&&(i.charCodeAt(o)&1024)!==0){A.eG(a,r,"Invalid character")
n=j
m=n}else{if((o&64512)===55296){l=r+1
if(l<c){k=a.charCodeAt(l)
if((k&64512)===56320){o=65536+((o&1023)<<10)+(k&1023)
n=2}}}m=A.vr(o)}if(p==null){p=new A.Z("")
l=p}else l=p
l.a=(l.a+=B.a.t(a,q,r))+m
r+=n
q=r}}if(p==null)return j
if(q<c){s=B.a.t(a,q,c)
p.a+=s}s=p.a
return s.charCodeAt(0)==0?s:s},
xG(a){if(B.a.K(a,"."))return!0
return B.a.c7(a,"/.")!==-1},
dv(a){var s,r,q,p,o,n
if(!A.xG(a))return a
s=A.u([],t.s)
for(r=a.split("/"),q=r.length,p=!1,o=0;o<q;++o){n=r[o]
if(n===".."){if(s.length!==0){s.pop()
if(s.length===0)s.push("")}p=!0}else{p="."===n
if(!p)s.push(n)}}if(p)s.push("")
return B.c.bp(s,"/")},
vu(a,b){var s,r,q,p,o,n
if(!A.xG(a))return!b?A.xz(a):a
s=A.u([],t.s)
for(r=a.split("/"),q=r.length,p=!1,o=0;o<q;++o){n=r[o]
if(".."===n){if(s.length!==0&&B.c.gaP(s)!=="..")s.pop()
else s.push("..")
p=!0}else{p="."===n
if(!p)s.push(n.length===0&&s.length===0?"./":n)}}if(s.length===0)return"./"
if(p)s.push("")
if(!b)s[0]=A.xz(s[0])
return B.c.bp(s,"/")},
xz(a){var s,r,q=a.length
if(q>=2&&A.xA(a.charCodeAt(0)))for(s=1;s<q;++s){r=a.charCodeAt(s)
if(r===58)return B.a.t(a,0,s)+"%3A"+B.a.a0(a,s+1)
if(r>127||(u.S.charCodeAt(r)&8)===0)break}return a},
C6(a,b){if(a.ef("package")&&a.c==null)return A.y8(b,0,b.length)
return-1},
C3(a,b){var s,r,q
for(s=0,r=0;r<2;++r){q=a.charCodeAt(b+r)
if(48<=q&&q<=57)s=s*16+q-48
else{q|=32
if(97<=q&&q<=102)s=s*16+q-87
else throw A.b(A.H("Invalid URL encoding",null))}}return s},
vv(a,b,c,d,e){var s,r,q,p,o=b
for(;;){if(!(o<c)){s=!0
break}r=a.charCodeAt(o)
if(r<=127)q=r===37
else q=!0
if(q){s=!1
break}++o}if(s)if(B.l===d)return B.a.t(a,b,c)
else p=new A.bn(B.a.t(a,b,c))
else{p=A.u([],t.t)
for(q=a.length,o=b;o<c;++o){r=a.charCodeAt(o)
if(r>127)throw A.b(A.H("Illegal percent encoding in URI",null))
if(r===37){if(o+3>q)throw A.b(A.H("Truncated URI",null))
p.push(A.C3(a,o+1))
o+=2}else p.push(r)}}return d.aI(p)},
xA(a){var s=a|32
return 97<=s&&s<=122},
x3(a,b,c){var s,r,q,p,o,n,m,l,k="Invalid MIME type",j=A.u([b-1],t.t)
for(s=a.length,r=b,q=-1,p=null;r<s;++r){p=a.charCodeAt(r)
if(p===44||p===59)break
if(p===47){if(q<0){q=r
continue}throw A.b(A.ai(k,a,r))}}if(q<0&&r>b)throw A.b(A.ai(k,a,r))
while(p!==44){j.push(r);++r
for(o=-1;r<s;++r){p=a.charCodeAt(r)
if(p===61){if(o<0)o=r}else if(p===59||p===44)break}if(o>=0)j.push(o)
else{n=B.c.gaP(j)
if(p!==44||r!==n+7||!B.a.S(a,"base64",n+1))throw A.b(A.ai("Expecting '='",a,r))
break}}j.push(r)
m=r+1
if((j.length&1)===1)a=B.aM.oc(a,m,s)
else{l=A.xH(a,m,s,256,!0,!1)
if(l!=null)a=B.a.c9(a,m,s,l)}return new A.ps(a,j,c)},
y6(a,b,c,d,e){var s,r,q
for(s=b;s<c;++s){r=a.charCodeAt(s)^96
if(r>95)r=31
q='\xe1\x01\x01\x01\x01\x01\x01\x01\x01\x01\x01\x01\x01\x01\x01\x01\x01\x01\x01\x01\x01\x01\x01\x01\x01\x01\x01\xe1\xe1\xe1\x01\xe1\xe1\x01\x01\x01\x01\x01\x01\x01\x01\x01\x01\x01\x01\x01\x01\x01\x01\x01\x01\x01\x01\x01\x01\x01\x01\x01\x01\xe1\xe3\xe1\xe1\x01\xe1\x01\xe1\xcd\x01\xe1\x01\x01\x01\x01\x01\x01\x01\x01\x0e\x03\x01\x01\x01\x01\x01\x01\x01\x01\x01\x01"\x01\xe1\x01\xe1\xac\xe1\x01\x01\x01\x01\x01\x01\x01\x01\x01\x01\x01\x01\x01\x01\x01\x01\x01\x01\x01\x01\x01\x01\x01\x01\x01\x01\xe1\xe1\xe1\x01\xe1\xe1\x01\x01\x01\x01\x01\x01\x01\x01\x01\x01\x01\x01\x01\x01\x01\x01\x01\x01\x01\x01\x01\x01\x01\x01\x01\x01\xe1\xea\xe1\xe1\x01\xe1\x01\xe1\xcd\x01\xe1\x01\x01\x01\x01\x01\x01\x01\x01\x01\n\x01\x01\x01\x01\x01\x01\x01\x01\x01\x01"\x01\xe1\x01\xe1\xac\xeb\x8b\x8b\x8b\x8b\x8b\x8b\x8b\x8b\x8b\x8b\x8b\x8b\x8b\x8b\x8b\x8b\x8b\x8b\x8b\x8b\x8b\x8b\x8b\x8b\x8b\x8b\xeb\xeb\xeb\x8b\xeb\xeb\x8b\x8b\x8b\x8b\x8b\x8b\x8b\x8b\x8b\x8b\x8b\x8b\x8b\x8b\x8b\x8b\x8b\x8b\x8b\x8b\x8b\x8b\x8b\x8b\x8b\x8b\xeb\x83\xeb\xeb\x8b\xeb\x8b\xeb\xcd\x8b\xeb\x8b\x8b\x8b\x8b\x8b\x8b\x8b\x8b\x92\x83\x8b\x8b\x8b\x8b\x8b\x8b\x8b\x8b\x8b\x8b\xeb\x8b\xeb\x8b\xeb\xac\xeb\v\v\v\v\v\v\v\v\v\v\v\v\v\v\v\v\v\v\v\v\v\v\v\v\v\v\xeb\xeb\xeb\v\xeb\xeb\v\v\v\v\v\v\v\v\v\v\v\v\v\v\v\v\v\v\v\v\v\v\v\v\v\v\xebD\xeb\xeb\v\xeb\v\xeb\xcd\v\xeb\v\v\v\v\v\v\v\v\x12D\v\v\v\v\v\v\v\v\v\v\xeb\v\xeb\v\xeb\xac\xe5\x05\x05\x05\x05\x05\x05\x05\x05\x05\x05\x05\x05\x05\x05\x05\x05\x05\x05\x05\x05\x05\x05\x05\x05\x05\x05\xe5\xe5\xe5\x05\xe5D\xe5\xe5\xe5\xe5\xe5\xe5\xe5\xe5\xe5\xe5\xe5\xe5\xe5\xe5\xe5\xe5\xe5\xe5\xe5\xe5\xe5\xe5\xe5\xe5\xe5\xe5\xe8\x8a\xe5\xe5\x05\xe5\x05\xe5\xcd\x05\xe5\x05\x05\x05\x05\x05\x05\x05\x05\x05\x8a\x05\x05\x05\x05\x05\x05\x05\x05\x05\x05f\x05\xe5\x05\xe5\xac\xe5\x05\x05\x05\x05\x05\x05\x05\x05\x05\x05\x05\x05\x05\x05\x05\x05\x05\x05\x05\x05\x05\x05\x05\x05\x05\x05\xe5\xe5\xe5\x05\xe5D\xe5\xe5\xe5\xe5\xe5\xe5\xe5\xe5\xe5\xe5\xe5\xe5\xe5\xe5\xe5\xe5\xe5\xe5\xe5\xe5\xe5\xe5\xe5\xe5\xe5\xe5\xe5\x8a\xe5\xe5\x05\xe5\x05\xe5\xcd\x05\xe5\x05\x05\x05\x05\x05\x05\x05\x05\x05\x8a\x05\x05\x05\x05\x05\x05\x05\x05\x05\x05f\x05\xe5\x05\xe5\xac\xe7\xe7\xe7\xe7\xe7\xe7\xe7\xe7\xe7\xe7\xe7\xe7\xe7\xe7\xe7\xe7\xe7\xe7\xe7\xe7\xe7\xe7\xe7\xe7\xe7\xe7\xe7\xe7\xe7\xe7\xe7\xe7D\xe7\xe7\xe7\xe7\xe7\xe7\xe7\xe7\xe7\xe7\xe7\xe7\xe7\xe7\xe7\xe7\xe7\xe7\xe7\xe7\xe7\xe7\xe7\xe7\xe7\xe7\xe7\x8a\xe7\xe7\xe7\xe7\xe7\xe7\xcd\xe7\xe7\xe7\xe7\xe7\xe7\xe7\xe7\xe7\xe7\xe7\x8a\xe7\x07\x07\x07\x07\x07\x07\x07\x07\x07\xe7\xe7\xe7\xe7\xe7\xac\xe7\xe7\xe7\xe7\xe7\xe7\xe7\xe7\xe7\xe7\xe7\xe7\xe7\xe7\xe7\xe7\xe7\xe7\xe7\xe7\xe7\xe7\xe7\xe7\xe7\xe7\xe7\xe7\xe7\xe7\xe7\xe7D\xe7\xe7\xe7\xe7\xe7\xe7\xe7\xe7\xe7\xe7\xe7\xe7\xe7\xe7\xe7\xe7\xe7\xe7\xe7\xe7\xe7\xe7\xe7\xe7\xe7\xe7\xe7\x8a\xe7\xe7\xe7\xe7\xe7\xe7\xcd\xe7\xe7\xe7\xe7\xe7\xe7\xe7\xe7\xe7\xe7\xe7\x8a\x07\x07\x07\x07\x07\x07\x07\x07\x07\x07\xe7\xe7\xe7\xe7\xe7\xac\b\b\b\b\b\b\b\b\b\b\b\b\b\b\b\b\b\b\b\b\b\b\b\b\b\b\b\b\b\b\b\b\b\b\b\b\b\b\b\b\b\b\b\b\b\b\b\b\b\b\b\b\b\b\b\b\b\b\b\b\b\x05\b\b\b\b\b\b\b\b\b\b\b\b\b\b\b\b\b\b\b\b\b\b\b\b\b\b\b\b\b\b\b\b\b\b\xeb\v\v\v\v\v\v\v\v\v\v\v\v\v\v\v\v\v\v\v\v\v\v\v\v\v\v\xeb\xeb\xeb\v\xeb\xeb\v\v\v\v\v\v\v\v\v\v\v\v\v\v\v\v\v\v\v\v\v\v\v\v\v\v\xeb\xea\xeb\xeb\v\xeb\v\xeb\xcd\v\xeb\v\v\v\v\v\v\v\v\x10\xea\v\v\v\v\v\v\v\v\v\v\xeb\v\xeb\v\xeb\xac\xeb\v\v\v\v\v\v\v\v\v\v\v\v\v\v\v\v\v\v\v\v\v\v\v\v\v\v\xeb\xeb\xeb\v\xeb\xeb\v\v\v\v\v\v\v\v\v\v\v\v\v\v\v\v\v\v\v\v\v\v\v\v\v\v\xeb\xea\xeb\xeb\v\xeb\v\xeb\xcd\v\xeb\v\v\v\v\v\v\v\v\x12\n\v\v\v\v\v\v\v\v\v\v\xeb\v\xeb\v\xeb\xac\xeb\v\v\v\v\v\v\v\v\v\v\v\v\v\v\v\v\v\v\v\v\v\v\v\v\v\v\xeb\xeb\xeb\v\xeb\xeb\v\v\v\v\v\v\v\v\v\v\v\v\v\v\v\v\v\v\v\v\v\v\v\v\v\v\xeb\xea\xeb\xeb\v\xeb\v\xeb\xcd\v\xeb\v\v\v\v\v\v\v\v\v\n\v\v\v\v\v\v\v\v\v\v\xeb\v\xeb\v\xeb\xac\xec\f\f\f\f\f\f\f\f\f\f\f\f\f\f\f\f\f\f\f\f\f\f\f\f\f\f\xec\xec\xec\f\xec\xec\f\f\f\f\f\f\f\f\f\f\f\f\f\f\f\f\f\f\f\f\f\f\f\f\f\f\xec\xec\xec\xec\f\xec\f\xec\xcd\f\xec\f\f\f\f\f\f\f\f\f\xec\f\f\f\f\f\f\f\f\f\f\xec\f\xec\f\xec\f\xed\r\r\r\r\r\r\r\r\r\r\r\r\r\r\r\r\r\r\r\r\r\r\r\r\r\r\xed\xed\xed\r\xed\xed\r\r\r\r\r\r\r\r\r\r\r\r\r\r\r\r\r\r\r\r\r\r\r\r\r\r\xed\xed\xed\xed\r\xed\r\xed\xed\r\xed\r\r\r\r\r\r\r\r\r\xed\r\r\r\r\r\r\r\r\r\r\xed\r\xed\r\xed\r\xe1\x01\x01\x01\x01\x01\x01\x01\x01\x01\x01\x01\x01\x01\x01\x01\x01\x01\x01\x01\x01\x01\x01\x01\x01\x01\x01\xe1\xe1\xe1\x01\xe1\xe1\x01\x01\x01\x01\x01\x01\x01\x01\x01\x01\x01\x01\x01\x01\x01\x01\x01\x01\x01\x01\x01\x01\x01\x01\x01\x01\xe1\xea\xe1\xe1\x01\xe1\x01\xe1\xcd\x01\xe1\x01\x01\x01\x01\x01\x01\x01\x01\x0f\xea\x01\x01\x01\x01\x01\x01\x01\x01\x01\x01"\x01\xe1\x01\xe1\xac\xe1\x01\x01\x01\x01\x01\x01\x01\x01\x01\x01\x01\x01\x01\x01\x01\x01\x01\x01\x01\x01\x01\x01\x01\x01\x01\x01\xe1\xe1\xe1\x01\xe1\xe1\x01\x01\x01\x01\x01\x01\x01\x01\x01\x01\x01\x01\x01\x01\x01\x01\x01\x01\x01\x01\x01\x01\x01\x01\x01\x01\xe1\xe9\xe1\xe1\x01\xe1\x01\xe1\xcd\x01\xe1\x01\x01\x01\x01\x01\x01\x01\x01\x01\t\x01\x01\x01\x01\x01\x01\x01\x01\x01\x01"\x01\xe1\x01\xe1\xac\xeb\v\v\v\v\v\v\v\v\v\v\v\v\v\v\v\v\v\v\v\v\v\v\v\v\v\v\xeb\xeb\xeb\v\xeb\xeb\v\v\v\v\v\v\v\v\v\v\v\v\v\v\v\v\v\v\v\v\v\v\v\v\v\v\xeb\xea\xeb\xeb\v\xeb\v\xeb\xcd\v\xeb\v\v\v\v\v\v\v\v\x11\xea\v\v\v\v\v\v\v\v\v\v\xeb\v\xeb\v\xeb\xac\xeb\v\v\v\v\v\v\v\v\v\v\v\v\v\v\v\v\v\v\v\v\v\v\v\v\v\v\xeb\xeb\xeb\v\xeb\xeb\v\v\v\v\v\v\v\v\v\v\v\v\v\v\v\v\v\v\v\v\v\v\v\v\v\v\xeb\xe9\xeb\xeb\v\xeb\v\xeb\xcd\v\xeb\v\v\v\v\v\v\v\v\v\t\v\v\v\v\v\v\v\v\v\v\xeb\v\xeb\v\xeb\xac\xeb\v\v\v\v\v\v\v\v\v\v\v\v\v\v\v\v\v\v\v\v\v\v\v\v\v\v\xeb\xeb\xeb\v\xeb\xeb\v\v\v\v\v\v\v\v\v\v\v\v\v\v\v\v\v\v\v\v\v\v\v\v\v\v\xeb\xea\xeb\xeb\v\xeb\v\xeb\xcd\v\xeb\v\v\v\v\v\v\v\v\x13\xea\v\v\v\v\v\v\v\v\v\v\xeb\v\xeb\v\xeb\xac\xeb\v\v\v\v\v\v\v\v\v\v\v\v\v\v\v\v\v\v\v\v\v\v\v\v\v\v\xeb\xeb\xeb\v\xeb\xeb\v\v\v\v\v\v\v\v\v\v\v\v\v\v\v\v\v\v\v\v\v\v\v\v\v\v\xeb\xea\xeb\xeb\v\xeb\v\xeb\xcd\v\xeb\v\v\v\v\v\v\v\v\v\xea\v\v\v\v\v\v\v\v\v\v\xeb\v\xeb\v\xeb\xac\xf5\x15\x15\x15\x15\x15\x15\x15\x15\x15\x15\x15\x15\x15\x15\x15\x15\x15\x15\x15\x15\x15\x15\x15\x15\x15\x15\xf5\xf5\xf5\xf5\xf5\xf5\xf5\xf5\xf5\xf5\xf5\xf5\xf5\xf5\xf5\xf5\xf5\xf5\xf5\xf5\xf5\xf5\xf5\xf5\xf5\xf5\xf5\xf5\xf5\xf5\xf5\xf5\xf5\xf5\xf5\xf5\xf5\xf5\xf5\xf5\xf5\xf5\xf5\xf5\xf5\xf5\xf5\xf5\xf5\xf5\xf5\xf5\xf5\xf5\xf5\xf5\xf5\xf5\xf5\xf5\xf5\xf5\xf5\xf5\xf5\xf5\xf5\xf5\xf5\xf5\x15\x15\x15\x15\x15\x15\x15\x15\x15\x15\x15\x15\x15\x15\x15\x15\x15\x15\x15\x15\x15\x15\x15\x15\x15\x15\xf5\xf5\xf5\xf5\xf5\xf5\xf5\xf5\xf5\xf5\xf5\xf5\xf5\xf5\xf5\xf5\xf5\xf5\xf5\xf5\xf5\xf5\xf5\xf5\xf5\xf5\xf5\xf5\xf5\xf5\xf5\xf5\xf5\xf5\xf5\xf5\xf5\xf5\xf5\xf5\xf5\xf5\xf5\xf5\xf5\xf5\xf5\xf5\x15\xf5\x15\x15\xf5\x15\x15\x15\x15\x15\x15\x15\x15\x15\x15\xf5\xf5\xf5\xf5\xf5\xf5'.charCodeAt(d*96+r)
d=q&31
e[q>>>5]=s}return d},
xq(a){if(a.b===7&&B.a.K(a.a,"package")&&a.c<=0)return A.y8(a.a,a.e,a.f)
return-1},
y8(a,b,c){var s,r,q
for(s=b,r=0;s<c;++s){q=a.charCodeAt(s)
if(q===47)return r!==0?s:-1
if(q===37||q===58)return-1
r|=q^46}return-1},
xQ(a,b,c){var s,r,q,p,o,n
for(s=a.length,r=0,q=0;q<s;++q){p=b.charCodeAt(c+q)
o=a.charCodeAt(q)^p
if(o!==0){if(o===32){n=p|o
if(97<=n&&n<=122){r=32
continue}}return-1}}return r},
az:function az(a,b,c){this.a=a
this.b=b
this.c=c},
qC:function qC(){},
qD:function qD(){},
jR:function jR(a,b){this.a=a
this.$ti=b},
bR:function bR(a,b,c){this.a=a
this.b=b
this.c=c},
bS:function bS(a){this.a=a},
r8:function r8(){},
V:function V(){},
hR:function hR(a){this.a=a},
c3:function c3(){},
a1:function a1(a,b,c,d){var _=this
_.a=a
_.b=b
_.c=c
_.d=d},
e0:function e0(a,b,c,d,e,f){var _=this
_.e=a
_.f=b
_.a=c
_.b=d
_.c=e
_.d=f},
fi:function fi(a,b,c,d,e){var _=this
_.f=a
_.a=b
_.b=c
_.c=d
_.d=e},
fO:function fO(a){this.a=a},
jl:function jl(a){this.a=a},
aU:function aU(a){this.a=a},
i6:function i6(a){this.a=a},
iP:function iP(){},
fF:function fF(){},
jQ:function jQ(a){this.a=a},
aS:function aS(a,b,c){this.a=a
this.b=b
this.c=c},
ir:function ir(){},
m:function m(){},
K:function K(a,b,c){this.a=a
this.b=b
this.$ti=c},
D:function D(){},
k:function k(){},
ko:function ko(){},
Z:function Z(a){this.a=a},
pt:function pt(a){this.a=a},
hz:function hz(a,b,c,d,e,f,g){var _=this
_.a=a
_.b=b
_.c=c
_.d=d
_.e=e
_.f=f
_.r=g
_.y=_.x=_.w=$},
ps:function ps(a,b,c){this.a=a
this.b=b
this.c=c},
bh:function bh(a,b,c,d,e,f,g,h){var _=this
_.a=a
_.b=b
_.c=c
_.d=d
_.e=e
_.f=f
_.r=g
_.w=h
_.x=null},
jN:function jN(a,b,c,d,e,f,g){var _=this
_.a=a
_.b=b
_.c=c
_.d=d
_.e=e
_.f=f
_.r=g
_.y=_.x=_.w=$},
ii:function ii(a){this.a=a},
xS(a,b,c,d){if(a)return""+d+"-"+c+"-begin"
if(b)return""+d+"-"+c+"-end"
return c},
y2(a){var s=$.eI.i(0,a)
if(s==null)return a
return a+"-"+A.q(s)},
Co(a){var s,r
if(!$.eI.F(a))return
s=$.eI.i(0,a)
s.toString
r=s-1
s=$.eI
if(r<=0)s.H(0,a)
else s.m(0,a,r)},
Fc(a,b,c,d,e){var s,r,q,p,o,n
if(c===9||c===11||c===10)return
if($.eL>1e4&&$.eI.a===0){$.kO().clearMarks()
$.kO().clearMeasures()
$.eL=0}s=c===1||c===5
r=c===2||c===7
q=A.xS(s,r,d,a)
if(s){p=$.eI.i(0,q)
if(p==null)p=0
$.eI.m(0,q,p+1)
q=A.y2(q)}o=$.kO()
o.toString
o.mark(q,$.z3().parse(e))
$.eL=$.eL+1
if(r){n=A.xS(!0,!1,d,a)
o=$.kO()
o.toString
o.measure(d,A.y2(n),q)
$.eL=$.eL+1
A.Co(n)}B.b.mH($.eL,0,10001)},
F_(a){if(a==null||a.a===0)return"{}"
return B.h.b8(a)},
tM:function tM(){},
tK:function tK(){},
vf:function vf(a,b){this.a=a
this.b=b},
yl(){return v.G},
Ag(a){return a},
A8(a){return a},
Aa(a){return a},
v9(a){return a},
Cn(a,b){var s,r,q
if(t.mT.b(a))return a
s=t.g.a(v.G.Error)
r=A.q(a)
r=A.Dn(s,["Wrapped Dart error thrown from converted Future. See 'error'and 'stack' properties.\n"+r])
if(t.d9.b(a))A.r("Attempting to box non-Dart object.")
q={}
q[$.z2()]=a
r.error=q
r.stack=b.j(0)
return r},
wm(a){return new v.G.Promise(A.b7(new A.mK(a)))},
iN:function iN(a){this.a=a},
mK:function mK(a){this.a=a},
mI:function mI(a){this.a=a},
mJ:function mJ(a){this.a=a},
tJ(a){var s
if(typeof a=="function")throw A.b(A.H("Attempting to rewrap a JS function.",null))
s=function(b,c){return function(){return b(c)}}(A.Ce,a)
s[$.dD()]=a
return s},
by(a){var s
if(typeof a=="function")throw A.b(A.H("Attempting to rewrap a JS function.",null))
s=function(b,c){return function(d){return b(c,d,arguments.length)}}(A.Cf,a)
s[$.dD()]=a
return s},
b7(a){var s
if(typeof a=="function")throw A.b(A.H("Attempting to rewrap a JS function.",null))
s=function(b,c){return function(d,e){return b(c,d,e,arguments.length)}}(A.Cg,a)
s[$.dD()]=a
return s},
kB(a){var s
if(typeof a=="function")throw A.b(A.H("Attempting to rewrap a JS function.",null))
s=function(b,c){return function(d,e,f){return b(c,d,e,f,arguments.length)}}(A.Ch,a)
s[$.dD()]=a
return s},
eK(a){var s
if(typeof a=="function")throw A.b(A.H("Attempting to rewrap a JS function.",null))
s=function(b,c){return function(d,e,f,g){return b(c,d,e,f,g,arguments.length)}}(A.Ci,a)
s[$.dD()]=a
return s},
vD(a){var s
if(typeof a=="function")throw A.b(A.H("Attempting to rewrap a JS function.",null))
s=function(b,c){return function(d,e,f,g,h){return b(c,d,e,f,g,h,arguments.length)}}(A.Cj,a)
s[$.dD()]=a
return s},
Ce(a){return a.$0()},
Cf(a,b,c){if(c>=1)return a.$1(b)
return a.$0()},
Cg(a,b,c,d){if(d>=2)return a.$2(b,c)
if(d===1)return a.$1(b)
return a.$0()},
Ch(a,b,c,d,e){if(e>=3)return a.$3(b,c,d)
if(e===2)return a.$2(b,c)
if(e===1)return a.$1(b)
return a.$0()},
Ci(a,b,c,d,e,f){if(f>=4)return a.$4(b,c,d,e)
if(f===3)return a.$3(b,c,d)
if(f===2)return a.$2(b,c)
if(f===1)return a.$1(b)
return a.$0()},
Cj(a,b,c,d,e,f,g){if(g>=5)return a.$5(b,c,d,e,f)
if(g===4)return a.$4(b,c,d,e)
if(g===3)return a.$3(b,c,d)
if(g===2)return a.$2(b,c)
if(g===1)return a.$1(b)
return a.$0()},
y_(a){return a==null||A.kC(a)||typeof a=="number"||typeof a=="string"||t.jx.b(a)||t.p.b(a)||t.nn.b(a)||t.m6.b(a)||t.i7.b(a)||t.bW.b(a)||t.mC.b(a)||t.pk.b(a)||t.kI.b(a)||t.lo.b(a)||t.fW.b(a)},
DT(a){if(A.y_(a))return a
return new A.uk(new A.dq(t.mp)).$1(a)},
ud(a,b){return a[b]},
yf(a,b,c){return a[b].apply(a,c)},
Dn(a,b){var s,r
if(b==null)return new a()
if(b instanceof Array)switch(b.length){case 0:return new a()
case 1:return new a(b[0])
case 2:return new a(b[0],b[1])
case 3:return new a(b[0],b[1],b[2])
case 4:return new a(b[0],b[1],b[2],b[3])}s=[null]
B.c.a7(s,b)
r=a.bind.apply(a,s)
String(r)
return new r()},
aq(a,b){var s=new A.l($.o,b.h("l<0>")),r=new A.a9(s,b.h("a9<0>"))
a.then(A.dz(new A.uB(r),1),A.dz(new A.uC(r),1))
return s},
uk:function uk(a){this.a=a},
uB:function uB(a){this.a=a},
uC:function uC(a){this.a=a},
yp(a,b){return Math.max(a,b)},
Aw(){return B.b3},
rG:function rG(){},
rH:function rH(a){this.a=a},
id:function id(a,b){this.a=a
this.b=b},
fS:function fS(a){this.a=a},
fG:function fG(a,b,c){var _=this
_.a=$
_.b=!1
_.c=a
_.e=b
_.$ti=c},
os:function os(){},
ot:function ot(a,b){this.a=a
this.b=b},
or:function or(){},
oq:function oq(a){this.a=a},
op:function op(a,b){this.a=a
this.b=b},
eC:function eC(a){this.a=a},
R:function R(){},
lp:function lp(a){this.a=a},
lq:function lq(a){this.a=a},
lr:function lr(a,b){this.a=a
this.b=b},
ls:function ls(a){this.a=a},
lt:function lt(a,b,c,d){var _=this
_.a=a
_.b=b
_.c=c
_.d=d},
f7:function f7(){},
eF:function eF(){},
d8:function d8(a){this.$ti=a},
ex:function ex(a,b,c){this.a=a
this.b=b
this.c=c},
iE:function iE(a){this.$ti=a},
wA(){throw A.b(A.Q(u.O))},
iL:function iL(){},
jo:function jo(){},
Ex(a){return new A.ct("Request aborted by `abortTrigger`",a)},
kV:function kV(){},
ct:function ct(a,b){this.a=a
this.b=b},
hV:function hV(){},
hW:function hW(){},
l7:function l7(){},
l8:function l8(){},
l9:function l9(){},
ya(a,b){var s
if(t.m.b(a)&&"AbortError"===a.name)return new A.ct("Request aborted by `abortTrigger`",b.b)
if(!(a instanceof A.bP)){s=J.bb(a)
if(B.a.K(s,"TypeError: "))s=B.a.a0(s,11)
a=new A.bP(s,b.b)}return a},
y4(a,b,c){A.ig(A.ya(a,c),b)},
Cd(a,b){return new A.bw(!1,new A.tA(a,b),t.fb)},
eN(a,b,c){return A.D_(a,b,c)},
D_(a,a0,a1){var s=0,r=A.i(t.H),q,p=2,o=[],n,m,l,k,j,i,h,g,f,e,d,c,b
var $async$eN=A.d(function(a2,a3){if(a2===1){o.push(a3)
s=p}for(;;)switch(s){case 0:e={}
d=a0.body
c=d==null?null:d.getReader()
s=c==null?3:4
break
case 3:s=5
return A.a(a1.n(),$async$eN)
case 5:s=1
break
case 4:e.a=null
e.b=e.c=!1
a1.f=new A.tN(e)
a1.r=new A.tO(e,c,a)
d=t.Z,k=t.m,j=t.D,i=t.h
case 6:n=null
p=9
s=12
return A.a(A.aq(c.read(),k),$async$eN)
case 12:n=a3
p=2
s=11
break
case 9:p=8
b=o.pop()
m=A.E(b)
l=A.M(b)
s=!e.c?13:14
break
case 13:e.b=!0
d=A.ya(m,a)
k=l
j=a1.b
if(j>=4)A.r(a1.aq())
if((j&1)!==0){j=a1.ga6()
j.aa(d,k==null?B.t:k)}s=15
return A.a(a1.n(),$async$eN)
case 15:case 14:s=7
break
s=11
break
case 8:s=2
break
case 11:if(n.done){a1.iM()
s=7
break}else{g=n.value
g.toString
d.a(g)
f=a1.b
if(f>=4)A.r(a1.aq())
if((f&1)!==0)a1.ga6().N(g)}g=a1.b
s=((g&1)!==0?(a1.ga6().e&4)!==0:(g&2)===0)?16:17
break
case 16:g=e.a
s=18
return A.a((g==null?e.a=new A.a9(new A.l($.o,j),i):g).a,$async$eN)
case 18:case 17:if((a1.b&1)===0){s=7
break}s=6
break
case 7:case 1:return A.f(q,r)
case 2:return A.e(o.at(-1),r)}})
return A.h($async$eN,r)},
i_:function i_(a){this.b=!1
this.c=a},
ld:function ld(a){this.a=a},
le:function le(a){this.a=a},
tA:function tA(a,b){this.a=a
this.b=b},
tN:function tN(a){this.a=a},
tO:function tO(a,b,c){this.a=a
this.b=b
this.c=c},
cN:function cN(a){this.a=a},
lo:function lo(a){this.a=a},
wd(a,b){return new A.bP(a,b)},
bP:function bP(a,b){this.a=a
this.b=b},
uM(a,b,c){var s=new Uint8Array(0),r=$.yF()
if(!r.b.test(a))A.r(A.aW(a,"method","Not a valid method"))
r=t.N
return new A.hM(c,s,a,b,A.v1(new A.l7(),new A.l8(),r,r))},
o8:function o8(){},
hM:function hM(a,b,c,d,e){var _=this
_.cx=a
_.y=b
_.a=c
_.b=d
_.r=e
_.w=!1},
jA:function jA(){},
j_(a){var s=0,r=A.i(t.b),q,p,o,n,m,l,k,j
var $async$j_=A.d(function(b,c){if(b===1)return A.e(c,r)
for(;;)switch(s){case 0:s=3
return A.a(a.w.h2(),$async$j_)
case 3:p=c
o=a.b
n=a.a
m=a.e
l=a.c
k=A.yB(p)
j=p.length
k=new A.e2(k,n,o,l,j,m,!1,!0)
k.eL(o,j,m,!1,!0,l,n)
q=k
s=1
break
case 1:return A.f(q,r)}})
return A.h($async$j_,r)},
vz(a){var s=a.i(0,"content-type")
if(s!=null)return A.wz(s)
return A.nB("application","octet-stream",null)},
e2:function e2(a,b,c,d,e,f,g,h){var _=this
_.w=a
_.a=b
_.b=c
_.c=d
_.d=e
_.e=f
_.f=g
_.r=h},
AN(a,b,c,d,e,f,g,h){var s=new A.cw(A.yA(a),h,b,g,c,d,!1,!0)
s.eL(b,c,d,!1,!0,g,h)
return s},
cw:function cw(a,b,c,d,e,f,g,h){var _=this
_.w=a
_.a=b
_.b=c
_.c=d
_.d=e
_.e=f
_.f=g
_.r=h},
jf:function jf(a,b,c,d,e,f,g,h){var _=this
_.w=a
_.a=b
_.b=c
_.c=d
_.d=e
_.e=f
_.f=g
_.r=h},
zv(a){return a.toLowerCase()},
eY:function eY(a,b,c){this.a=a
this.c=b
this.$ti=c},
wz(a){return A.Eg("media type",a,new A.nC(a))},
nB(a,b,c){var s=t.N
if(c==null)s=A.S(s,s)
else{s=new A.eY(A.Do(),A.S(s,t.gc),t.kj)
s.a7(0,c)}return new A.fs(a.toLowerCase(),b.toLowerCase(),new A.de(s,t.ph))},
fs:function fs(a,b,c){this.a=a
this.b=b
this.c=c},
nC:function nC(a){this.a=a},
nE:function nE(a){this.a=a},
nD:function nD(){},
DB(a){var s
a.iW($.z6(),"quoted string")
s=a.gfS().i(0,0)
return A.yx(B.a.t(s,1,s.length-1),$.z5(),new A.u8(),null)},
u8:function u8(){},
co:function co(a,b){this.a=a
this.b=b},
dT:function dT(a,b,c,d,e,f){var _=this
_.a=a
_.b=b
_.d=c
_.e=d
_.r=e
_.w=f},
v3(a){return $.Ai.cC(a,new A.nw(a))},
wx(a,b,c){var s=new A.dU(a,b,c)
if(b==null)s.c=B.m
else b.d.m(0,a,s)
return s},
dU:function dU(a,b,c){var _=this
_.a=a
_.b=b
_.c=null
_.d=c
_.f=null},
nw:function nw(a){this.a=a},
y1(a){return a},
yb(a,b){var s,r,q,p,o,n,m,l
for(s=b.length,r=1;r<s;++r){if(b[r]==null||b[r-1]!=null)continue
for(;s>=1;s=q){q=s-1
if(b[q]!=null)break}p=new A.Z("")
o=a+"("
p.a=o
n=A.a5(b)
m=n.h("da<1>")
l=new A.da(b,0,s,m)
l.kD(b,0,s,n.c)
m=o+new A.a8(l,new A.u0(),m.h("a8<X.E,j>")).bp(0,", ")
p.a=m
p.a=m+("): part "+(r-1)+" was null, but part "+r+" was not.")
throw A.b(A.H(p.j(0),null))}},
lR:function lR(a){this.a=a},
lS:function lS(){},
lT:function lT(){},
u0:function u0(){},
nm:function nm(){},
iQ(a,b){var s,r,q,p,o,n=b.k7(a)
b.bJ(a)
if(n!=null)a=B.a.a0(a,n.length)
s=t.s
r=A.u([],s)
q=A.u([],s)
s=a.length
if(s!==0&&b.bo(a.charCodeAt(0))){q.push(a[0])
p=1}else{q.push("")
p=0}for(o=p;o<s;++o)if(b.bo(a.charCodeAt(o))){r.push(B.a.t(a,p,o))
q.push(a[o])
p=o+1}if(p<s){r.push(B.a.a0(a,p))
q.push("")}return new A.nJ(b,n,r,q)},
nJ:function nJ(a,b,c,d){var _=this
_.a=a
_.b=b
_.d=c
_.e=d},
wB(a){return new A.iR(a)},
iR:function iR(a){this.a=a},
AP(){var s,r,q,p,o,n,m,l,k=null
if(A.vc().gao()!=="file")return $.hI()
if(!B.a.bG(A.vc().gaQ(),"/"))return $.hI()
s=A.xF(k,0,0)
r=A.xC(k,0,0,!1)
q=A.xE(k,0,0,k)
p=A.xB(k,0,0)
o=A.tn(k,"")
if(r==null)if(s.length===0)n=o!=null
else n=!0
else n=!1
if(n)r=""
n=r==null
m=!n
l=A.xD("a/b",0,3,k,"",m)
if(n&&!B.a.K(l,"/"))l=A.vu(l,m)
else l=A.dv(l)
if(A.hA("",s,n&&B.a.K(l,"//")?"":r,o,l,q,p).h3()==="a\\b")return $.kM()
return $.yJ()},
oU:function oU(){},
nK:function nK(a,b,c){this.d=a
this.e=b
this.f=c},
pu:function pu(a,b,c,d){var _=this
_.d=a
_.e=b
_.f=c
_.r=d},
pY:function pY(a,b,c,d){var _=this
_.d=a
_.e=b
_.f=c
_.r=d},
zr(){var s=$.o,r=t.D,q=t.h,p=new A.a9(new A.l(s,r),q),o=A.bp(t.A)
o.q(0,p)
return new A.hL(p,o,new A.a9(new A.l(s,r),q))},
hL:function hL(a,b,c){this.a=a
this.b=b
this.c=c},
kT:function kT(a,b,c){this.a=a
this.b=b
this.c=c},
kU:function kU(a,b){this.a=a
this.b=b},
cr:function cr(a,b,c,d){var _=this
_.a=a
_.b=b
_.c=c
_.d=d},
AY(a){switch(a){case"PUT":return B.bU
case"PATCH":return B.bT
case"DELETE":return B.bS
default:return null}},
f5:function f5(a,b,c,d,e,f,g,h){var _=this
_.a=a
_.b=b
_.c=c
_.d=d
_.e=e
_.f=f
_.r=g
_.w=h},
fQ:function fQ(a,b,c){this.c=a
this.a=b
this.b=c},
E0(a){var s=a.$ti.h("aK<B.T,bc>"),r=s.h("ce<B.T>")
return new A.cQ(new A.ce(new A.uy(),new A.aK(new A.uz(),a,s),r),r.h("cQ<B.T,I>"))},
uz:function uz(){},
uy:function uy(){},
uP(a){return new A.f4(a)},
oW(a){return A.AS(a)},
AS(a){var s=0,r=A.i(t.jM),q,p=2,o=[],n,m,l,k
var $async$oW=A.d(function(b,c){if(b===1){o.push(c)
s=p}for(;;)switch(s){case 0:p=4
s=7
return A.a(B.l.mQ(a.w),$async$oW)
case 7:n=c
m=A.wT(a,n)
q=m
s=1
break
p=2
s=6
break
case 4:p=3
k=o.pop()
if(t.L.b(A.E(k))){q=A.wU(a)
s=1
break}else throw k
s=6
break
case 3:s=2
break
case 6:case 1:return A.f(q,r)
case 2:return A.e(o.at(-1),r)}})
return A.h($async$oW,r)},
wV(a){var s,r,q
try{s=A.vM(A.vz(a.e)).aI(a.w)
r=A.wT(a,s)
return r}catch(q){if(t.L.b(A.E(q)))return A.wU(a)
else throw q}},
wT(a,b){var s,r,q=J.eU(B.h.c5(b,null),"error")
A:{if(t.f.b(q)){s=A.AR(q)
break A}s=null
break A}r=s==null?b:s
s=a.c
if(s==null)s="Request failed"
return new A.db(a.b,s+": "+r)},
wU(a){var s=a.c
if(s==null)s="Request failed"
return new A.db(a.b,s)},
AR(a){var s,r=a.i(0,"code"),q=a.i(0,"description"),p=a.i(0,"name"),o=a.i(0,"details")
if(typeof r!="string"||typeof q!="string")return null
s=(typeof p=="string"?r+("("+p+")"):r)+": "+q
if(typeof o=="string")s=s+", "+o
return s.charCodeAt(0)==0?s:s},
f4:function f4(a){this.a=a},
dZ:function dZ(a){this.a=a},
db:function db(a,b){this.a=a
this.b=b},
CR(){var s=A.wx("PowerSync",null,A.S(t.N,t.W))
if(s.b!=null)A.r(A.Q('Please set "hierarchicalLoggingEnabled" to true if you want to change the level on a non-root logger.'))
J.z(s.c,B.p)
s.c=B.p
s.f5().O(new A.tL())
return s},
tL:function tL(){},
cY:function cY(a){this.a=a},
vC(a){var s,r,q,p=A.bp(t.N)
for(s=a.gA(a);s.l();){r=s.gp()
q=A.DD(r)
if(q!=null)p.q(0,q)
else if(!B.a.K(r,"ps_"))p.q(0,r)}return p},
bc:function bc(a){this.a=a},
i0(a,b){var s=0,r=A.i(t.G),q
var $async$i0=A.d(function(c,d){if(c===1)return A.e(d,r)
for(;;)switch(s){case 0:s=3
return A.a(a.aC(b,B.n),$async$i0)
case 3:q=d
s=1
break
case 1:return A.f(q,r)}})
return A.h($async$i0,r)},
lh(a){var s=0,r=A.i(t.N),q,p
var $async$lh=A.d(function(b,c){if(b===1)return A.e(c,r)
for(;;)switch(s){case 0:s=3
return A.a(A.i0(a,"SELECT powersync_client_id() as client_id"),$async$lh)
case 3:p=c
q=A.ak(p.gah(p).i(0,"client_id"))
s=1
break
case 1:return A.f(q,r)}})
return A.h($async$lh,r)},
uN(a,b,c,d){return a.mv(new A.lm(b,d),c,d)},
eX(a,b){var s=0,r=A.i(t.y),q,p,o,n,m
var $async$eX=A.d(function(c,d){if(c===1)return A.e(d,r)
for(;;)switch(s){case 0:s=3
return A.a(a.op(new A.lk(),t.I),$async$eX)
case 3:p=d
if(p==null){q=!1
s=1
break}o=a
n=A
m=p
s=5
return A.a(b.$0(),$async$eX)
case 5:s=4
return A.a(o.b_(new n.ll(m,d),t.y),$async$eX)
case 4:q=d
s=1
break
case 1:return A.f(q,r)}})
return A.h($async$eX,r)},
lj(a){var s=0,r=A.i(t.d_),q,p,o,n,m,l,k,j,i,h,g
var $async$lj=A.d(function(b,c){if(b===1)return A.e(c,r)
for(;;)switch(s){case 0:s=3
return A.a(a.dA("SELECT * FROM ps_crud ORDER BY id ASC LIMIT 1"),$async$lj)
case 3:g=c
if(g==null)p=null
else{o=B.h.c5(A.ak(g.i(0,"data")),null)
p=A.O(g.i(0,"id"))
n=J.aa(o)
m=A.AY(A.ak(n.i(o,"op")))
m.toString
l=A.ak(n.i(o,"type"))
k=A.ak(n.i(o,"id"))
j=A.O(g.i(0,"tx_id"))
i=t.h9
h=i.a(n.i(o,"data"))
i=i.a(n.i(o,"old"))
i=new A.f5(p,j,m,l,k,A.ky(n.i(o,"metadata")),h,i)
p=i}q=p
s=1
break
case 1:return A.f(q,r)}})
return A.h($async$lj,r)},
li(a){var s=0,r=A.i(t.y),q,p
var $async$li=A.d(function(b,c){if(b===1)return A.e(c,r)
for(;;)switch(s){case 0:s=3
return A.a(A.i0(a,"SELECT 1 FROM ps_crud LIMIT 1"),$async$li)
case 3:p=c
q=!p.gE(p)
s=1
break
case 1:return A.f(q,r)}})
return A.h($async$li,r)},
lf(a,b,c){var s=0,r=A.i(t.N),q
var $async$lf=A.d(function(d,e){if(d===1)return A.e(e,r)
for(;;)switch(s){case 0:s=3
return A.a(a.b_(new A.lg(b,c),t.N),$async$lf)
case 3:q=e
s=1
break
case 1:return A.f(q,r)}})
return A.h($async$lf,r)},
iT(a,b,c){var s=0,r=A.i(t.T),q,p
var $async$iT=A.d(function(d,e){if(d===1)return A.e(e,r)
for(;;)switch(s){case 0:p=A
s=3
return A.a(a.bw("SELECT CAST(powersync_control(?, ?) AS TEXT)",[b,c]),$async$iT)
case 3:q=p.ky(e.b[0])
s=1
break
case 1:return A.f(q,r)}})
return A.h($async$iT,r)},
d3(a,b,c){var s=0,r=A.i(t.T),q
var $async$d3=A.d(function(d,e){if(d===1)return A.e(e,r)
for(;;)switch(s){case 0:s=3
return A.a(A.iT(a,b+"_checkpoint_request_id",c),$async$d3)
case 3:q=e
s=1
break
case 1:return A.f(q,r)}})
return A.h($async$d3,r)},
nM(a){var s=0,r=A.i(t.N),q,p
var $async$nM=A.d(function(b,c){if(b===1)return A.e(c,r)
for(;;)switch(s){case 0:s=3
return A.a(A.d3(a,"next",null),$async$nM)
case 3:p=c
p.toString
q=p
s=1
break
case 1:return A.f(q,r)}})
return A.h($async$nM,r)},
lm:function lm(a,b){this.a=a
this.b=b},
lk:function lk(){},
ll:function ll(a,b){this.a=a
this.b=b},
lg:function lg(a,b){this.a=a
this.b=b},
dH:function dH(a){this.a=a},
ly:function ly(a,b,c){this.a=a
this.b=b
this.c=c},
lz:function lz(a,b){this.a=a
this.b=b},
ca:function ca(){},
hi:function hi(){},
ej:function ej(a){this.a=a},
h4:function h4(){},
A3(a){return A.A2(a)},
A2(a){var s,r,q,p,o,n,m,l,k,j="UpdateSyncStatus",i="EstablishSyncStream",h="FetchCredentials",g="CloseSyncStream",f="DidCompleteSync",e="CheckpointDelayedDueToLocalData",d="HandleDiagnostics"
A:{s=a.i(0,"LogLine")
if(s==null)r=a.F("LogLine")
else r=!0
if(r){t.f.a(s)
r=new A.fq(A.ak(s.i(0,"severity")),A.ak(s.i(0,"line")))
break A}q=a.i(0,j)
if(q==null)r=a.F(j)
else r=!0
if(r){r=t.f
r=new A.fP(A.zJ(r.a(r.a(q).i(0,"status"))))
break A}p=a.i(0,i)
if(p==null)r=a.F(i)
else r=!0
if(r){r=A.zS(t.f.a(p))
break A}o=a.i(0,h)
if(o==null)r=a.F(h)
else r=!0
if(r){r=new A.fc(A.aV(t.f.a(o).i(0,"did_expire")))
break A}n=a.i(0,g)
if(n==null)r=a.F(g)
else r=!0
if(r){t.f.a(n)
r=new A.dI(A.aV(n.i(0,"hide_disconnect")))
break A}m=a.i(0,f)
if(m==null)r=a.F(f)
else r=!0
if(r){r=B.aP
break A}l=a.i(0,e)
if(l==null)r=a.F(e)
else r=!0
if(r){r=B.aO
break A}k=a.i(0,d)
if(k==null)r=a.F(d)
else r=!0
if(r){r=new A.fg(t.f.a(k))
break A}r=new A.fN(a)
break A}return r},
zS(a){var s=t.f,r=s.a(a.i(0,"request")),q=a.i(0,"checkpoint_request")
A:{if(q==null){s=null
break A}s.a(q)
s=new A.lx(A.ak(q.i(0,"client_id")),A.ak(q.i(0,"checkpoint_request_id")))
break A}return new A.dN(r,s)},
zJ(a){var s,r,q,p,o,n=A.aV(a.i(0,"connected"))
A.aV(a.i(0,"connecting"))
s=A.u([],t.cH)
for(r=J.a0(t.j.a(a.i(0,"priority_status"))),q=t.f;r.l();)s.push(A.zK(q.a(r.gp())))
p=a.i(0,"downloading")
A:{if(p==null)break A
A.zN(q.a(p))
break A}s=J.dE(t.ia.a(a.i(0,"streams")),new A.lW(),t.em)
A.an(s,s.$ti.h("X.E"))
o=A.ky(a.i(0,"internal_last_applied_checkpoint_request_id"))
B:{if(o==null){s=null
break B}s=new A.cY(v.G.BigInt(o))
break B}return new A.lV(a,n,s)},
zK(a){var s,r=A.O(a.i(0,"priority")),q=A.vw(a.i(0,"has_synced")),p=a.i(0,"last_synced_at")
A:{if(p==null){s=null
break A}s=A.mv(A.O(p))
break A}return new A.kc(q,s,r)},
zN(a){return new A.mw(t.f.a(a.i(0,"buckets")).cA(0,new A.mx(),t.N,t.cV))},
fq:function fq(a,b){this.a=a
this.b=b},
dN:function dN(a,b){this.a=a
this.b=b},
lx:function lx(a,b){this.a=a
this.b=b},
fP:function fP(a){this.a=a},
lV:function lV(a,b,c){this.a=a
this.b=b
this.r=c},
lW:function lW(){},
mw:function mw(a){this.a=a},
mx:function mx(){},
fc:function fc(a){this.a=a},
dI:function dI(a){this.a=a},
f8:function f8(){},
f_:function f_(){},
fg:function fg(a){this.a=a},
fN:function fN(a){this.a=a},
nl:function nl(a,b){this.a=a
this.b=b},
AA(a){var s=a.a
return s==null?B.L:s},
AB(a){var s=a.b
return s==null?B.K:s},
fK:function fK(a,b,c,d,e,f,g,h,i){var _=this
_.a=a
_.b=b
_.c=c
_.d=d
_.e=e
_.f=f
_.r=g
_.w=h
_.x=i},
lw:function lw(){},
fo:function fo(){},
d6:function d6(a){this.a=a},
oV:function oV(a,b){this.a=a
this.b=b},
wW(a,b){if(B.v.D(0,b))return null
else return b==null?a:b},
aJ:function aJ(a,b,c,d){var _=this
_.a=a
_.b=b
_.c=c
_.d=d},
p2:function p2(){},
zI(a){var s,r,q,p,o,n,m,l,k,j,i=A.ak(a.i(0,"name")),h=t.h9.a(a.i(0,"parameters")),g=A.vx(a.i(0,"priority"))
A:{if(g!=null){s=g
break A}s=2147483647
break A}r=t.f.a(a.i(0,"progress"))
q=A.O(r.i(0,"total"))
r=A.O(r.i(0,"downloaded"))
p=A.aV(a.i(0,"active"))
o=A.aV(a.i(0,"is_default"))
n=A.aV(a.i(0,"has_explicit_subscription"))
m=a.i(0,"expires_at")
B:{if(m==null){l=null
break B}l=A.mv(A.O(m))
break B}k=a.i(0,"last_synced_at")
C:{if(k==null){j=null
break C}j=A.mv(A.O(k))
break C}return new A.dL(i,h,s,new A.k7(r,q),p,o,n,l,j)},
dL:function dL(a,b,c,d,e,f,g,h,i){var _=this
_.a=a
_.b=b
_.c=c
_.d=d
_.e=e
_.f=f
_.r=g
_.w=h
_.x=i},
yq(a,b){var s=null,r={},q=A.bG(s,s,s,s,!0,b)
r.a=null
r.b=!1
q.d=new A.us(r,a,q,b)
q.r=new A.ut(r)
q.e=new A.uu(r)
q.f=new A.uv(r)
return new A.a4(q,A.p(q).h("a4<1>"))},
E_(a){var s,r
for(s=a.length,r=0;r<a.length;a.length===s||(0,A.a6)(a),++r)a[r].ai()},
E4(a){var s,r
for(s=a.length,r=0;r<a.length;a.length===s||(0,A.a6)(a),++r)a[r].am()},
kE(a){var s=0,r=A.i(t.H)
var $async$kE=A.d(function(b,c){if(b===1)return A.e(c,r)
for(;;)switch(s){case 0:s=2
return A.a(A.mO(new A.a8(a,new A.u3(),A.a5(a).h("a8<1,n<~>>")),t.H),$async$kE)
case 2:return A.f(null,r)}})
return A.h($async$kE,r)},
E7(a,b){var s=null,r={},q=A.bG(s,s,s,s,!0,b)
r.a=!1
q.r=new A.uH(r,a.bb(new A.uI(q,b),new A.uJ(r,q),t.P))
return new A.a4(q,A.p(q).h("a4<1>"))},
B2(a,b,c,d,e,f){var s=new A.l($.o,t.D),r=new A.a9(s,t.h),q=a.O(null),p=new A.pv(e,r,q,f)
q.bt(p)
p.$1(c)
b.J(new A.pw(r,d,q))
return s},
Bn(a){return new A.ei(a,new DataView(new ArrayBuffer(4)))},
us:function us(a,b,c,d){var _=this
_.a=a
_.b=b
_.c=c
_.d=d},
ur:function ur(a,b,c){this.a=a
this.b=b
this.c=c},
up:function up(a,b){this.a=a
this.b=b},
uq:function uq(a,b){this.a=a
this.b=b},
ut:function ut(a){this.a=a},
uu:function uu(a){this.a=a},
uv:function uv(a){this.a=a},
u3:function u3(){},
uI:function uI(a,b){this.a=a
this.b=b},
uJ:function uJ(a,b){this.a=a
this.b=b},
uH:function uH(a,b){this.a=a
this.b=b},
pv:function pv(a,b,c,d){var _=this
_.a=a
_.b=b
_.c=c
_.d=d},
pw:function pw(a,b,c){this.a=a
this.b=b
this.c=c},
ei:function ei(a,b){var _=this
_.a=a
_.b=b
_.c=4
_.d=null},
vA(a){var s,r={},q=new A.l($.o,t.D)
r.a=null
s=new A.tG(r,new A.L(q,t.F))
r.a=A.jk(a,s)
return new A.N(q,s)},
Dc(a){var s="Sync service error"
if(a instanceof A.bP)return s
else if(a instanceof A.db)if(a.a===401)return"Authorization error"
else return s
else if(a instanceof A.a1||t.lW.b(a))return"Configuration error"
else if(a instanceof A.f4)return"Credentials error"
else if(a instanceof A.dZ)return"Protocol error"
else return J.w2(a).j(0)+": "+A.q(a)},
Ay(a){return new A.cs(a)},
eJ(a,b){if((a.a.a.a&30)===0)return!1
return b instanceof A.bP||b instanceof A.bA},
oE:function oE(a,b,c,d,e,f,g,h,i,j,k,l,m,n,o,p){var _=this
_.a=a
_.b=b
_.c=c
_.d=d
_.e=e
_.f=f
_.r=g
_.w=h
_.x=i
_.y=j
_.z=null
_.Q=k
_.as=l
_.at=null
_.ax=m
_.ay=n
_.ch=o
_.CW=p
_.cx=null},
oS:function oS(a,b){this.a=a
this.b=b},
oH:function oH(a,b,c){this.a=a
this.b=b
this.c=c},
oI:function oI(a){this.a=a},
oF:function oF(a,b,c){this.a=a
this.b=b
this.c=c},
oR:function oR(a,b,c){this.a=a
this.b=b
this.c=c},
oQ:function oQ(a,b){this.a=a
this.b=b},
oP:function oP(){},
oJ:function oJ(a){this.a=a},
oK:function oK(a,b,c){this.a=a
this.b=b
this.c=c},
oL:function oL(a){this.a=a},
oO:function oO(a,b,c){this.a=a
this.b=b
this.c=c},
oM:function oM(a,b){this.a=a
this.b=b},
oN:function oN(){},
oG:function oG(a,b){this.a=a
this.b=b},
tG:function tG(a,b){this.a=a
this.b=b},
qd:function qd(a,b,c){var _=this
_.a=a
_.b=b
_.c=c
_.d=!1},
qe:function qe(){},
qk:function qk(a){this.a=a},
qj:function qj(a){this.a=a},
qi:function qi(){},
qf:function qf(a,b){this.a=a
this.b=b},
qg:function qg(a){this.a=a},
qh:function qh(a){this.a=a},
dK:function dK(a,b){this.a=a
this.b=b},
cs:function cs(a){this.a=a},
fR:function fR(){},
fM:function fM(){},
ff:function ff(a){this.a=a},
f0:function f0(a,b){this.a=a
this.b=b},
BP(a,b){var s=null,r=new A.ke(a,b,A.bG(s,s,s,s,!0,t.p))
r.kL(a,b)
return r},
e1:function e1(a){this.a=a
this.b=0},
o7:function o7(a,b){this.a=a
this.b=b},
ke:function ke(a,b,c){var _=this
_.a=a
_.b=b
_.c=c
_.d=!1},
rW:function rW(a){this.a=a},
Ew(a){var s
if(t.p.b(a)){s=B.e.gau(a)
if(a.byteOffset===0&&J.zl(s)===a.length)return t.a.a(s)}return t.a.a(B.e.gau(new Uint8Array(A.vB(a))))},
v5:function v5(a){this.a=a},
vn:function vn(a){this.a=!1
this.b=a
this.c=null},
zG(a,b){var s=new A.ci(b)
s.kz(a,b)
return s},
AT(a){var s=null,r=new A.fG(B.aG,A.S(t.ir,t.mQ),t.a9),q=t.pp
r.a=A.bG(r.gmf(),r.glJ(),r.gmg(),r.gmi(),!0,q)
q=new A.e9(a,new A.fK(s,s,s,s,B.ao,s,s,s,!0),r,A.bG(s,s,s,s,!1,q),{},A.S(t.hM,t.eL),A.u([],t.bN))
q.kE(a)
return q},
p3:function p3(a){this.a=a},
p4:function p4(a){this.a=a},
ci:function ci(a){var _=this
_.a=$
_.b=a
_.f=_.e=_.d=_.c=null},
lO:function lO(a){this.a=a},
lN:function lN(a){this.a=a},
lP:function lP(a){this.a=a},
e9:function e9(a,b,c,d,e,f,g){var _=this
_.a=a
_.b=b
_.c="{}"
_.d=c
_.e=d
_.f=null
_.r=e
_.w=null
_.x=f
_.y=g},
p1:function p1(a){this.a=a},
oX:function oX(a,b,c){this.a=a
this.b=b
this.c=c},
oY:function oY(a,b,c){this.a=a
this.b=b
this.c=c},
oZ:function oZ(a){this.a=a},
p_:function p_(a){this.a=a},
p0:function p0(a){this.a=a},
fV:function fV(a,b,c,d){var _=this
_.a=a
_.b=b
_.c=c
_.d=d},
ho:function ho(a){this.a=a},
h3:function h3(a){this.a=a},
h0:function h0(a,b){this.a=a
this.b=b},
x2(a){var s=a.content
s=B.c.b9(s,new A.pr(),t.E)
s=A.an(s,s.$ti.h("X.E"))
return s},
wO(a){var s,r,q=a.endpoint,p=a.token,o=a.userId
if(o==null)o=null
if(a.expiresAt==null)s=null
else{s=a.expiresAt
s.toString
s=A.mv(A.O(s))}r=A.df(q)
if(!r.ef("http")&&!r.ef("https")||r.gbI().length===0)A.r(A.aW(q,"PowerSync endpoint must be a valid URL",null))
return new A.cr(q,p,o,s)},
wP(a){var s,r
A:{if(a==null){s=null
break A}if(B.v.D(0,a)){s=-1
break A}r=J.bb(a)
s=r
break A}return s},
B4(a,b){var s=null,r=t.S,q=$.o,p=A.bG(s,s,s,s,!1,t.l4),o=$.vZ()
r=new A.jy(A.S(r,t.kn),A.S(r,t.A),new A.a9(new A.l(q,t.D),t.h),a,b,p,o,s)
r.kG(s,s,s,a,b)
return r},
ad:function ad(a,b){this.a=a
this.b=b},
pr:function pr(){},
jy:function jy(a,b,c,d,e,f,g,h){var _=this
_.a=a
_.b=b
_.c=c
_.d=0
_.f=_.e=!1
_.w=_.r=null
_.y=d
_.z=e
_.Q=f
_.as=g
_.at=h},
q3:function q3(a){this.a=a},
pZ:function pZ(){},
q_:function q_(a,b){this.a=a
this.b=b},
q0:function q0(a,b){this.a=a
this.b=b},
q1:function q1(a,b,c,d){var _=this
_.a=a
_.b=b
_.c=c
_.d=d},
q2:function q2(a,b){this.a=a
this.b=b},
nY:function nY(a){this.a=a},
iZ:function iZ(a){this.a=a},
i3:function i3(){},
DV(){var s=null,r=v.G,q=r.location.href,p=t.m,o=A.bG(s,s,s,s,!0,p),n=t.cj
new A.q4(new A.r9(new A.nN(new A.r6(q)),new A.a4(o,A.p(o).h("a4<1>"))),new A.nL(),A.u([],t.az),A.S(t.S,t.lp),new A.dV(A.nu(n)),new A.dV(A.nu(n))).cv()
if($.z1())A.aC(r,"connect",new A.ul(new A.un(new A.um(new A.p3(A.S(t.N,t.mO)),o))),!1,p)
else A.aC(r,"message",o.gc4(o),!1,p)},
um:function um(a,b){this.a=a
this.b=b},
un:function un(a){this.a=a},
ul:function ul(a){this.a=a},
r9:function r9(a,b){this.a=a
this.b=b},
nL:function nL(){},
nN:function nN(a){this.a=a},
uS(a,b){if(b<0)A.r(A.ay("Offset may not be negative, was "+b+"."))
else if(b>a.c.length)A.r(A.ay("Offset "+b+u.D+a.gk(0)+"."))
return new A.il(a,b)},
oh:function oh(a,b,c){var _=this
_.a=a
_.b=b
_.c=c
_.d=null},
il:function il(a,b){this.a=a
this.b=b},
es:function es(a,b,c){this.a=a
this.b=b
this.c=c},
zY(a,b){var s=A.zZ(A.u([A.Bt(a,!0)],t.g7)),r=new A.nb(b).$0(),q=B.b.j(B.c.gaP(s).b+1),p=A.A_(s)?0:3,o=A.a5(s)
return new A.mS(s,r,null,1+Math.max(q.length,p),new A.a8(s,new A.mU(),o.h("a8<1,c>")).oq(0,B.aL),!A.DQ(new A.a8(s,new A.mV(),o.h("a8<1,k?>"))),new A.Z(""))},
A_(a){var s,r,q
for(s=0;s<a.length-1;){r=a[s];++s
q=a[s]
if(r.b+1!==q.b&&J.z(r.c,q.c))return!1}return!0},
zZ(a){var s,r,q=A.DG(a,new A.mX(),t.nf,t.K)
for(s=new A.b0(q,q.r,q.e);s.l();)J.w3(s.d,new A.mY())
s=A.p(q).h("aF<1,2>")
r=s.h("fb<m.E,bv>")
s=A.an(new A.fb(new A.aF(q,s),new A.mZ(),r),r.h("m.E"))
return s},
Bt(a,b){var s=new A.ry(a).$0()
return new A.aP(s,!0,null)},
Bv(a){var s,r,q,p,o,n,m=a.gag()
if(!B.a.W(m,"\r\n"))return a
s=a.gC().ga9()
for(r=m.length-1,q=0;q<r;++q)if(m.charCodeAt(q)===13&&m.charCodeAt(q+1)===10)--s
r=a.gG()
p=a.gM()
o=a.gC().gY()
p=A.j5(s,a.gC().ga8(),o,p)
o=A.hH(m,"\r\n","\n")
n=a.gaH()
return A.oi(r,p,o,A.hH(n,"\r\n","\n"))},
Bw(a){var s,r,q,p,o,n,m
if(!B.a.bG(a.gaH(),"\n"))return a
if(B.a.bG(a.gag(),"\n\n"))return a
s=B.a.t(a.gaH(),0,a.gaH().length-1)
r=a.gag()
q=a.gG()
p=a.gC()
if(B.a.bG(a.gag(),"\n")){o=A.u9(a.gaH(),a.gag(),a.gG().ga8())
o.toString
o=o+a.gG().ga8()+a.gk(a)===a.gaH().length}else o=!1
if(o){r=B.a.t(a.gag(),0,a.gag().length-1)
if(r.length===0)p=q
else{o=a.gC().ga9()
n=a.gM()
m=a.gC().gY()
p=A.j5(o-1,A.xk(s),m-1,n)
q=a.gG().ga9()===a.gC().ga9()?p:a.gG()}}return A.oi(q,p,r,s)},
Bu(a){var s,r,q,p,o
if(a.gC().ga8()!==0)return a
if(a.gC().gY()===a.gG().gY())return a
s=B.a.t(a.gag(),0,a.gag().length-1)
r=a.gG()
q=a.gC().ga9()
p=a.gM()
o=a.gC().gY()
p=A.j5(q-1,s.length-B.a.cz(s,"\n")-1,o-1,p)
return A.oi(r,p,s,B.a.bG(a.gaH(),"\n")?B.a.t(a.gaH(),0,a.gaH().length-1):a.gaH())},
xk(a){var s=a.length
if(s===0)return 0
else if(a.charCodeAt(s-1)===10)return s===1?0:s-B.a.eg(a,"\n",s-2)-1
else return s-B.a.cz(a,"\n")-1},
mS:function mS(a,b,c,d,e,f,g){var _=this
_.a=a
_.b=b
_.c=c
_.d=d
_.e=e
_.f=f
_.r=g},
nb:function nb(a){this.a=a},
mU:function mU(){},
mT:function mT(){},
mV:function mV(){},
mX:function mX(){},
mY:function mY(){},
mZ:function mZ(){},
mW:function mW(a){this.a=a},
nc:function nc(){},
n_:function n_(a){this.a=a},
n6:function n6(a,b,c){this.a=a
this.b=b
this.c=c},
n7:function n7(a,b){this.a=a
this.b=b},
n8:function n8(a){this.a=a},
n9:function n9(a,b,c,d,e,f,g){var _=this
_.a=a
_.b=b
_.c=c
_.d=d
_.e=e
_.f=f
_.r=g},
n4:function n4(a,b){this.a=a
this.b=b},
n5:function n5(a,b){this.a=a
this.b=b},
n0:function n0(a,b,c,d){var _=this
_.a=a
_.b=b
_.c=c
_.d=d},
n1:function n1(a,b,c){this.a=a
this.b=b
this.c=c},
n2:function n2(a,b,c){this.a=a
this.b=b
this.c=c},
n3:function n3(a,b,c,d){var _=this
_.a=a
_.b=b
_.c=c
_.d=d},
na:function na(a,b,c){this.a=a
this.b=b
this.c=c},
aP:function aP(a,b,c){this.a=a
this.b=b
this.c=c},
ry:function ry(a){this.a=a},
bv:function bv(a,b,c,d){var _=this
_.a=a
_.b=b
_.c=c
_.d=d},
j5(a,b,c,d){if(a<0)A.r(A.ay("Offset may not be negative, was "+a+"."))
else if(c<0)A.r(A.ay("Line may not be negative, was "+c+"."))
else if(b<0)A.r(A.ay("Column may not be negative, was "+b+"."))
return new A.bs(d,a,c,b)},
bs:function bs(a,b,c,d){var _=this
_.a=a
_.b=b
_.c=c
_.d=d},
j6:function j6(){},
j8:function j8(){},
AL(a,b,c){return new A.e4(c,a,b)},
j9:function j9(){},
e4:function e4(a,b,c){this.c=a
this.a=b
this.b=c},
e5:function e5(){},
oi(a,b,c,d){var s=new A.c1(d,a,b,c)
s.kC(a,b,c)
if(!B.a.W(d,c))A.r(A.H('The context line "'+d+'" must contain "'+c+'".',null))
if(A.u9(d,c,a.ga8())==null)A.r(A.H('The span text "'+c+'" must start at column '+(a.ga8()+1)+' in a line within "'+d+'".',null))
return s},
c1:function c1(a,b,c,d){var _=this
_.d=a
_.a=b
_.b=c
_.c=d},
AM(a){var s
switch(a){case 18:s=B.aj
break
case 23:s=B.ak
break
case 9:s=B.al
break
default:s=null
break}return s},
e6:function e6(a,b){this.a=a
this.b=b},
b5:function b5(a,b,c){this.a=a
this.b=b
this.c=c},
jd(a,b,c,d,e,f,g){return new A.d9(d,b,c,e,f,a,g)},
d9:function d9(a,b,c,d,e,f,g){var _=this
_.a=a
_.b=b
_.c=c
_.d=d
_.e=e
_.f=f
_.r=g},
on:function on(){},
me:function me(a,b,c){var _=this
_.a=a
_.b=b
_.c=c
_.f=_.e=_.d=null
_.r=!1},
mn:function mn(a){this.a=a},
mm:function mm(a){this.a=a},
mo:function mo(a){this.a=a},
mk:function mk(a){this.a=a},
mj:function mj(a){this.a=a},
ml:function ml(a){this.a=a},
mg:function mg(a){this.a=a},
mf:function mf(a){this.a=a},
mh:function mh(a){this.a=a},
mi:function mi(a,b){this.a=a
this.b=b},
cC:function cC(a,b,c,d,e){var _=this
_.a=a
_.b=!1
_.c=b
_.d=null
_.e=c
_.f=d
_.w=_.r=null
_.$ti=e},
t6:function t6(a,b){this.a=a
this.b=b},
t7:function t7(a,b,c){this.a=a
this.b=b
this.c=c},
t8:function t8(a,b,c){this.a=a
this.b=b
this.c=c},
oj:function oj(){},
e8:function e8(a,b,c){var _=this
_.a=a
_.b=b
_.d=c
_.e=null
_.f=!0
_.r=!1},
uV(a,b){var s=$.kL()
return new A.io(A.S(t.N,t.a_),s,a)},
io:function io(a,b,c){this.d=a
this.b=b
this.a=c},
jV:function jV(a,b,c){var _=this
_.a=a
_.b=b
_.c=c
_.d=0},
DZ(a){var s=J.zp(new v.G.URL(a,"file:///").pathname,"/")
return new A.c6(s,new A.ux(),A.a5(s).h("c6<1>"))},
ux:function ux(){},
lX:function lX(){},
bE:function bE(a,b,c){this.d=a
this.a=b
this.c=c},
aT:function aT(a,b){this.a=a
this.b=b},
kf:function kf(a){this.a=a
this.b=-1},
kg:function kg(){},
kh:function kh(){},
ki:function ki(){},
kj:function kj(){},
nI:function nI(a,b){this.a=a
this.b=b},
Ax(a){var s=a.f=!1,r=a.a
r=r.c.d.sqlite3_step(r.b)
A:{if(100===r){s=!0
break A}if(101===r||0===r)break A
s=a.bv(r,"step")}return s},
cS:function cS(){},
ng:function ng(){},
f6:function f6(a){this.a=a},
ec(a){return new A.c5(a)},
w6(a,b){var s,r,q,p
if(b==null)b=$.kL()
for(s=a.length,r=a.$flags|0,q=0;q<s;++q){p=b.ek(256)
r&2&&A.A(a)
a[q]=p}},
c5:function c5(a){this.a=a},
fE:function fE(a){this.a=a},
aB:function aB(){},
hY:function hY(){},
hX:function hX(){},
E5(a,b){var s=null,r=new A.d0(t.kk)
return A.E6(a,new A.q9(s,s,s,s,s,s,s,s,new A.uE(new A.uD(r,A.tJ(new A.uF(r)))),s,s,s,s),b)},
di:function di(a){var _=this
_.d=a
_.c=_.b=_.a=null},
uF:function uF(a){this.a=a},
uD:function uD(a,b){this.a=a
this.b=b},
uE:function uE(a){this.a=a},
pH:function pH(a){this.a=a},
pC:function pC(a,b,c){this.a=a
this.b=b
this.c=c},
pJ:function pJ(a,b,c,d){var _=this
_.a=a
_.b=b
_.c=c
_.d=d},
pI:function pI(a,b,c){this.b=a
this.c=b
this.d=c},
dg:function dg(){},
cx:function cx(){},
ee:function ee(a,b,c){this.a=a
this.b=b
this.c=c},
b9(a){var s,r,q
try{a.$0()
return 0}catch(r){q=A.E(r)
if(q instanceof A.c5){s=q
return s.a}else return 1}},
i8:function i8(a){this.b=this.a=$
this.d=a},
m1:function m1(a,b,c){this.a=a
this.b=b
this.c=c},
lZ:function lZ(a,b,c,d,e){var _=this
_.a=a
_.b=b
_.c=c
_.d=d
_.e=e},
m3:function m3(a,b,c,d,e){var _=this
_.a=a
_.b=b
_.c=c
_.d=d
_.e=e},
m5:function m5(a,b,c,d){var _=this
_.a=a
_.b=b
_.c=c
_.d=d},
m7:function m7(a,b){this.a=a
this.b=b},
m0:function m0(a){this.a=a},
m6:function m6(a,b,c,d,e){var _=this
_.a=a
_.b=b
_.c=c
_.d=d
_.e=e},
mb:function mb(a,b,c,d,e){var _=this
_.a=a
_.b=b
_.c=c
_.d=d
_.e=e},
m9:function m9(a,b){this.a=a
this.b=b},
m8:function m8(a,b){this.a=a
this.b=b},
m2:function m2(a,b,c){this.a=a
this.b=b
this.c=c},
m4:function m4(a,b){this.a=a
this.b=b},
ma:function ma(a,b){this.a=a
this.b=b},
m_:function m_(a,b,c){this.a=a
this.b=b
this.c=c},
eV:function eV(a,b){this.a=a
this.$ti=b},
kW:function kW(a,b,c,d){var _=this
_.a=a
_.b=b
_.c=c
_.d=d},
kY:function kY(a,b,c,d){var _=this
_.a=a
_.b=b
_.c=c
_.d=d},
kX:function kX(a,b,c){this.a=a
this.b=b
this.c=c},
bB(a,b){var s=new A.l($.o,b.h("l<0>")),r=new A.L(s,b.h("L<0>")),q=t.m
A.aC(a,"success",new A.lF(r,a,b),!1,q)
A.aC(a,"error",new A.lG(r,a),!1,q)
return s},
zF(a,b){var s=new A.l($.o,b.h("l<0>")),r=new A.L(s,b.h("L<0>")),q=t.m
A.aC(a,"success",new A.lK(r,a,b),!1,q)
A.aC(a,"error",new A.lL(r,a),!1,q)
A.aC(a,"blocked",new A.lM(r),!1,q)
return s},
dm:function dm(a,b){var _=this
_.c=_.b=_.a=null
_.d=a
_.$ti=b},
r1:function r1(a,b){this.a=a
this.b=b},
r2:function r2(a,b){this.a=a
this.b=b},
lF:function lF(a,b,c){this.a=a
this.b=b
this.c=c},
lG:function lG(a,b){this.a=a
this.b=b},
lK:function lK(a,b,c){this.a=a
this.b=b
this.c=c},
lL:function lL(a,b){this.a=a
this.b=b},
lM:function lM(a){this.a=a},
uG(){var s=v.G.navigator
if("storage" in s)return s.storage
return null},
wk(a,b,c){var s=a.read(b,c)
return s},
wl(a,b,c){var s=a.write(b,c)
return s},
zU(a){var s=t.om
if(!(v.G.Symbol.asyncIterator in a))A.r(A.H("Target object does not implement the async iterable interface",null))
return new A.aK(new A.mD(),new A.eV(a,s),s.h("aK<B.T,v>"))},
mD:function mD(){},
pD:function pD(a){this.a=a},
pE:function pE(a){this.a=a},
pG(a,b){var s=0,r=A.i(t.w),q,p,o
var $async$pG=A.d(function(c,d){if(c===1)return A.e(d,r)
for(;;)switch(s){case 0:p=v.G
o=A
s=3
return A.a(A.aq(p.fetch(new p.URL(a,A.P(p.location).href),null),t.m),$async$pG)
case 3:q=o.pF(d,null)
s=1
break
case 1:return A.f(q,r)}})
return A.h($async$pG,r)},
pF(a,b){var s=0,r=A.i(t.w),q,p,o,n,m
var $async$pF=A.d(function(c,d){if(c===1)return A.e(d,r)
for(;;)switch(s){case 0:p=new A.i8(A.S(t.S,t.ie))
o=A
n=A
m=A
s=3
return A.a(new A.pD(p).ei(a),$async$pF)
case 3:q=new o.ed(new n.pH(m.B3(d,p)))
s=1
break
case 1:return A.f(q,r)}})
return A.h($async$pF,r)},
ed:function ed(a){this.a=a},
Bx(a){var s=new A.h9(a,new A.L(new A.l($.o,t.D),t.F),a.objectStore("files"),a.objectStore("blocks"))
s.kJ(a)
return s},
iq(a,b,c){var s=0,r=A.i(t.cF),q,p,o,n,m,l
var $async$iq=A.d(function(d,e){if(d===1)return A.e(e,r)
for(;;)switch(s){case 0:p=t.N
o=new A.l2(a)
n=A.uV("dart-memory",null)
m=$.kL()
l=new A.cl(o,n,new A.d0(t.p3),A.bp(p),A.S(p,t.S),m,b)
l.r=!1
s=3
return A.a(o.el(),$async$iq)
case 3:s=4
return A.a(l.cU(),$async$iq)
case 4:q=l
s=1
break
case 1:return A.f(q,r)}})
return A.h($async$iq,r)},
l2:function l2(a){this.a=null
this.b=a},
l5:function l5(a){this.a=a},
l4:function l4(a,b,c){this.a=a
this.b=b
this.c=c},
l3:function l3(a){this.a=a},
h9:function h9(a,b,c,d){var _=this
_.a=a
_.b=b
_.c=!1
_.d=c
_.e=d},
rB:function rB(a){this.a=a},
rC:function rC(a){this.a=a},
rA:function rA(a){this.a=a},
rD:function rD(a,b,c){this.a=a
this.b=b
this.c=c},
rF:function rF(a,b){this.a=a
this.b=b},
rE:function rE(a,b){this.a=a
this.b=b},
rd:function rd(a,b,c){this.a=a
this.b=b
this.c=c},
re:function re(a,b){this.a=a
this.b=b},
k2:function k2(a,b){this.a=a
this.b=b},
cl:function cl(a,b,c,d,e,f,g){var _=this
_.d=a
_.f=_.e=!1
_.r=!0
_.w=b
_.x=c
_.y=d
_.z=e
_.b=f
_.a=g},
ne:function ne(a,b,c){this.a=a
this.b=b
this.c=c},
nf:function nf(){},
nd:function nd(a,b){this.a=a
this.b=b},
jW:function jW(a,b,c){this.a=a
this.b=b
this.c=c},
rz:function rz(a,b){this.a=a
this.b=b},
aD:function aD(){},
h7:function h7(a,b){var _=this
_.w=a
_.d=b
_.c=_.b=_.a=null},
h2:function h2(a,b,c){var _=this
_.w=a
_.x=b
_.d=c
_.c=_.b=_.a=null},
en:function en(a,b,c){var _=this
_.w=a
_.x=b
_.d=c
_.c=_.b=_.a=null},
eH:function eH(a,b,c,d,e){var _=this
_.w=a
_.x=b
_.y=c
_.z=d
_.d=e
_.c=_.b=_.a=null},
wQ(a){var s=A.uV("dart-memory",null),r=$.kL()
return new A.e3(s,r,a)},
j1(a,b){var s=0,r=A.i(t.mt),q,p,o,n,m,l,k,j
var $async$j1=A.d(function(c,d){if(c===1)return A.e(d,r)
for(;;)switch(s){case 0:j=A.uG()
if(j==null)throw A.b(A.ec(1))
p=t.m
s=3
return A.a(A.aq(j.getDirectory(),p),$async$j1)
case 3:o=d
n=A.DZ(a),m=J.a0(n.a),n=new A.eg(m,n.b),l=null
case 4:if(!n.l()){s=6
break}s=7
return A.a(A.aq(o.getDirectoryHandle(m.gp(),{create:!0}),p),$async$j1)
case 7:k=d
case 5:l=o,o=k
s=4
break
case 6:q=new A.N(l,o)
s=1
break
case 1:return A.f(q,r)}})
return A.h($async$j1,r)},
j2(a){var s=0,r=A.i(t.m),q
var $async$j2=A.d(function(b,c){if(b===1)return A.e(c,r)
for(;;)switch(s){case 0:s=3
return A.a(A.j1(a,!0),$async$j2)
case 3:q=c.b
s=1
break
case 1:return A.f(q,r)}})
return A.h($async$j2,r)},
of(a,b){var s=0,r=A.i(t.g_),q,p
var $async$of=A.d(function(c,d){if(c===1)return A.e(d,r)
for(;;)switch(s){case 0:if(A.uG()==null)throw A.b(A.ec(1))
p=A
s=3
return A.a(A.j2(a),$async$of)
case 3:q=p.oe(d,!1,b)
s=1
break
case 1:return A.f(q,r)}})
return A.h($async$of,r)},
oe(a,b,c){var s=0,r=A.i(t.g_),q,p
var $async$oe=A.d(function(d,e){if(d===1)return A.e(e,r)
for(;;)switch(s){case 0:p=A.wQ(c)
s=3
return A.a(p.bM(a,!1),$async$oe)
case 3:q=p
s=1
break
case 1:return A.f(q,r)}})
return A.h($async$oe,r)},
dO:function dO(a,b,c){this.c=a
this.a=b
this.b=c},
e3:function e3(a,b,c){var _=this
_.d=null
_.e=a
_.b=b
_.a=c},
og:function og(a,b){this.a=a
this.b=b},
kk:function kk(a,b,c){var _=this
_.a=a
_.b=b
_.c=c
_.d=0},
rT:function rT(a,b,c,d){var _=this
_.a=a
_.b=b
_.c=c
_.d=d},
B3(a,b){var s=A.P(a.exports.memory)
b.b!==$&&A.yz()
b.b=s
s=new A.px(s,b,a.exports)
s.kF(a,b)
return s},
q8(a,b){var s,r=A.b3(a.buffer,b,null)
for(s=0;r[s]!==0;)++s
return s},
eh(a,b){var s=a.buffer,r=A.q8(a,b)
return B.l.aI(A.b3(s,b,r))},
ve(a,b,c){var s
if(b===0)return null
s=a.buffer
return B.l.aI(A.b3(s,b,c==null?A.q8(a,b):c))},
px:function px(a,b,c){var _=this
_.b=a
_.c=b
_.d=c
_.w=_.r=null},
py:function py(a){this.a=a},
pz:function pz(a){this.a=a},
pA:function pA(a){this.a=a},
pB:function pB(a){this.a=a},
u6(){var s=0,r=A.i(t.ja),q,p,o,n,m,l
var $async$u6=A.d(function(a,b){if(a===1)return A.e(b,r)
for(;;)switch(s){case 0:m=new v.G.MessageChannel()
l=$.hJ()
s=l!=null?3:5
break
case 3:p=A.CZ()
s=6
return A.a(A.ef(l,p,null,null,!1),$async$u6)
case 6:o=b
s=4
break
case 5:o=null
p=null
case 4:n=m.port2
q=new A.N({port:m.port1,lockName:p},new A.dJ(n,p,o))
s=1
break
case 1:return A.f(q,r)}})
return A.h($async$u6,r)},
CZ(){var s,r
for(s=0,r="channel-close-";s<16;++s)r+=A.aQ(97+$.z7().ek(26))
return r.charCodeAt(0)==0?r:r},
zw(a){return new A.eZ(a)},
dJ:function dJ(a,b,c){this.a=a
this.b=b
this.c=c},
nP:function nP(){},
nT:function nT(a){this.a=a},
nU:function nU(a){this.a=a},
nS:function nS(a){this.a=a},
nR:function nR(a){this.a=a},
nQ:function nQ(a){this.a=a},
nV:function nV(a,b,c){this.a=a
this.b=b
this.c=c},
eZ:function eZ(a){this.a=a},
Az(a,b){var s=t.H
s=new A.iY(a,b,new A.a9(new A.l($.o,t.ny),t.mE),A.c2(!1,t.e1),new A.jM(A.c2(!1,s)),new A.jM(A.c2(!1,s)))
s.kA(a,b)
return s},
B5(a,b){var s=t.m,r=A.c2(!1,s),q=new A.l($.o,t.D),p=t.S
s=new A.jz(r,b,a.a,new A.a9(q,t.h),A.S(p,t.br),A.S(p,s))
s.hm(a)
q.J(r.gaG())
return s},
zL(a,b,c,d){var s=A.nu(t.cj)
return new A.mc(d,new A.dV(s),A.bp(t.jC))},
jM:function jM(a){this.a=null
this.b=a},
iY:function iY(a,b,c,d,e,f){var _=this
_.a=a
_.b=b
_.c=c
_.d=null
_.e=d
_.f=e
_.r=f},
o2:function o2(a){this.a=a},
o3:function o3(a){this.a=a},
nZ:function nZ(a){this.a=a},
o4:function o4(a){this.a=a},
o5:function o5(a){this.a=a},
o6:function o6(a){this.a=a},
o0:function o0(a,b,c,d){var _=this
_.a=a
_.b=b
_.c=c
_.d=d},
o_:function o_(a,b,c){this.a=a
this.b=b
this.c=c},
o1:function o1(a,b,c){this.a=a
this.b=b
this.c=c},
jz:function jz(a,b,c,d,e,f){var _=this
_.w=a
_.x=b
_.a=c
_.b=d
_.d=_.c=null
_.e=0
_.f=e
_.r=f},
mc:function mc(a,b,c){this.d=a
this.e=b
this.z=c},
md:function md(){},
i7:function i7(a){this.a=a},
lY:function lY(a,b){this.c=a
this.a=b},
cy:function cy(){},
r5:function r5(){},
ik(a,b,c){var s=0,r=A.i(t.eZ),q,p,o
var $async$ik=A.d(function(d,e){if(d===1)return A.e(e,r)
for(;;)switch(s){case 0:s=3
return A.a(A.j2(a),$async$ik)
case 3:p=e
o=A.wQ(c)
s=b?4:5
break
case 4:s=6
return A.a(o.bM(p,!0),$async$ik)
case 6:case 5:q=new A.ij(o,p,b)
s=1
break
case 1:return A.f(q,r)}})
return A.h($async$ik,r)},
ij:function ij(a,b,c){this.a=a
this.b=b
this.c=c},
mR:function mR(a,b,c){var _=this
_.a=a
_.b=b
_.c=c
_.d=0},
ef(a,b,c,d,e){var s,r,q={},p=new A.l($.o,t.fV),o=new A.L(p,t.l6)
q.a=null
s={steal:e}
if(c!=null)s.signal=c
r=t.X
A.im(A.aq(a.request(b,s,A.by(new A.pQ(q,o))),r),new A.pR(q,d,o),r,t.K)
return p},
pQ:function pQ(a,b){this.a=a
this.b=b},
pR:function pR(a,b,c){this.a=a
this.b=b
this.c=c},
bU:function bU(a){this.a=a},
i9:function i9(a,b,c,d,e){var _=this
_.a=a
_.b=b
_.c=c
_.d=d
_.e=e
_.r=_.f=null},
mq:function mq(a,b,c,d){var _=this
_.a=a
_.b=b
_.c=c
_.d=d},
mp:function mp(a,b){this.a=a
this.b=b},
mr:function mr(a){this.a=a},
dV:function dV(a){this.a=!1
this.b=a},
nH:function nH(a,b){this.a=a
this.b=b},
nG:function nG(a,b,c,d,e){var _=this
_.a=a
_.b=b
_.c=c
_.d=d
_.e=e},
nF:function nF(a,b,c,d){var _=this
_.a=a
_.b=b
_.c=c
_.d=d},
zC(a){var s,r,q,p,o=A.u([],t.kC),n=t.c.a(a.a),m=t.k.b(n)?n:new A.ae(n,A.a5(n).h("ae<1,j>"))
for(s=J.aa(m),r=0;r<s.gk(m)/2;++r){q=r*2
o.push(new A.N(A.mB(B.bw,s.i(m,q)),s.i(m,q+1)))}s=A.aV(a.b)
q=A.aV(a.c)
p=A.aV(a.d)
return new A.cT(o,s,q,A.aV(a.g),p)},
cT:function cT(a,b,c,d,e){var _=this
_.a=a
_.b=b
_.c=c
_.d=d
_.e=e},
AC(a){var s
if(J.z(a.t,"errorResponse")){s=A.zO(a)
if(s!=null&&s instanceof A.bm)return s
else return new A.d5(a.e,s)}else return new A.d5("Did not respond with expected type, got "+A.q(a),null)},
zO(a){var s=a.s
switch(s==null?null:A.O(s)){case 0:s=A.zP(t.c.a(a.r))
break
case 1:s=B.B
break
default:s=null
break}return s},
zP(a){var s,r,q,p,o=null,n=a.length>=8,m=o,l=o,k=o,j=o,i=o,h=o,g=o
if(n){s=a[0]
m=a[1]
l=a[2]
k=a[3]
j=a[4]
i=a[5]
h=a[6]
g=a[7]}else s=o
if(!n)throw A.b(A.C("Pattern matching error"))
n=new A.mC()
l=A.O(A.bx(l))
A.ak(s)
r=n.$1(m)
q=n.$1(j)
if(i!=null&&h!=null){t.c.a(i)
t.a.a(h)
p=new A.cj(i,h,A.b3(h,0,o))}else p=o
n=n.$1(k)
A.xO(g)
return new A.d9(s,r,l,g==null?o:A.O(g),n,q,p)},
zQ(a){var s,r,q,p,o,n,m=null,l=a.r
A:{if(l==null){s=m
break A}s=A.va(l)
break A}r=a.b
if(r==null)r=m
q=a.e
if(q==null)q=m
p=a.f
if(p==null)p=m
o=s==null
n=o?m:s.a
s=o?m:s.b
o=a.d
if(o==null)o=m
return[a.a,r,a.c,q,p,n,s,o]},
AD(a4,a5){var s,r,q,p,o,n,m,l,k,j,i,h,g,f,e,d,c,b,a=null,a0=v.G,a1=new a0.Array(),a2=new a0.ArrayBuffer(512),a3=new A.mR(a2,512,"transfer" in a2)
a5.iF(a4)
for(s=a4.a,r=s.c,s=s.b,q=r.d,r=r.b,p=0,o=!0;A.Ax(a4);){if(o){p=q.sqlite3_column_count(s)
o=!1}n=a3.d
m=a3.d=n+p
if(m>a3.b)a3.lv(m)
m=new a0.DataView(a3.a,n,p)
l=new a0.Array(p)
for(k=0;k<p;++k){switch(q.sqlite3_column_type(s,k)){case 1:j=q.sqlite3_column_int64(s,k)
i=a0.Number(j)
if(a0.Number.isSafeInteger(i)){j=i
h=B.U}else h=B.V
break
case 2:j=q.sqlite3_column_double(s,k)
h=B.W
break
case 3:g=q.sqlite3_column_text(s,k)
f=r.buffer
e=A.q8(r,g)
g=new Uint8Array(f,g,e)
d=new A.cF(!1).cP(g,0,a,!0)
j=d
h=B.X
break
case 4:g=q.sqlite3_column_bytes(s,k)
f=q.sqlite3_column_blob(s,k)
c=new Uint8Array(g)
e=r.buffer
g=new Uint8Array(e,f,g)
B.e.cg(c,0,g)
j=c
h=B.Y
break
case 5:default:j=a
h=B.Z}l[k]=j
m.setUint8(k,h.a)}a1.push(l)}b=new a0.Array(p)
for(k=0;k<p;++k){a0=q.sqlite3_column_name(s,k)
m=r.buffer
g=A.q8(r,a0)
a0=new Uint8Array(m,a0,g)
b[k]=new A.cF(!1).cP(a0,0,a,!0)}return A.yr(!1,b,0,0,a1,a,a3.oz(0))},
AE(a){var s,r,q,p,o,n,m,l,k,j,i,h=a.c
if(h!=null){s=t.k.b(h)?h:new A.ae(h,A.a5(h).h("ae<1,j>"))
s=J.dE(s,new A.oa(),t.N)
r=A.an(s,s.$ti.h("X.E"))
s=a.n
if(s!=null){s=t.fi.b(s)?s:new A.ae(s,A.a5(s).h("ae<1,j?>"))
s=J.dE(s,new A.ob(),t.T)
A.an(s,s.$ti.h("X.E"))}s=a.v
q=s==null?null:A.b3(s,0,null)
p=A.u([],t.dO)
s=a.r
s.toString
if(!t.mu.b(s))s=new A.ae(s,A.a5(s).h("ae<1,w<k?>>"))
s=J.a0(s)
o=q!=null
n=0
while(s.l()){m=s.gp()
l=[]
m=B.c.gA(m)
while(m.l()){k=m.gp()
if(o){j=q[n]
i=j>=8?B.w:B.I[j]}else i=B.w
l.push(i.iS(k));++n}p.push(l)}s=new A.bE(p,r,B.by)
s.kU()
return s}else return null},
DR(a){if(a==="sharedCompatibilityCheck"||a==="dedicatedCompatibilityCheck"||a==="dedicatedInSharedCompatibilityCheck")return!0
else return!1},
mC:function mC(){},
oa:function oa(){},
ob:function ob(){},
yr(a,b,c,d,e,f,g){return{c:b,n:f,v:g,r:e,x:a,y:c,i:d,t:"rowsResponse"}},
dA(a){var s,r,q,p,o=v.G,n=new o.Array()
switch(a.t){case"connect":n.push(a.r.port)
break
case"fileSystemAccess":s=a.b
if(s!=null)n.push(s)
break
case"runQuery":n.push(a.v)
break
case"simpleSuccessResponse":r=a.r
if(r!=null){o=o.ArrayBuffer
o=r instanceof o
q=r}else{q=null
o=!1}if(o)n.push(q)
break
case"endpointResponse":n.push(a.r.port)
break
case"rowsResponse":p=a.v
if(p!=null)n.push(p)
break}return n},
Dy(a,b,c,d,e){switch(a.t){case"abort":return b.$1(a)
case"notifyUpdate":case"notifyCommit":case"notifyRollback":return c.$1(a)
case"simpleSuccessResponse":case"endpointResponse":case"rowsResponse":case"errorResponse":return e.$1(a)
default:return d.$1(a)}},
ft:function ft(a,b){this.a=a
this.b=b},
o9:function o9(){},
zV(a){var s,r
for(s=0;s<5;++s){r=B.br[s]
if(r.c===a)return r}throw A.b(A.H("Unknown FS implementation: "+a,null))},
AU(a){var s,r,q,p,o,n,m,l,k,j=null
A:{if(a==null){s=j
r=B.Z
break A}q=A.hD(a)
p=q?a:j
if(q){s=p
r=B.U
break A}q=a instanceof A.az
if(q)o=a
else o=j
if(q){s=v.G.BigInt(o.j(0))
r=B.V
break A}q=typeof a=="number"
n=q?a:j
if(q){s=n
r=B.W
break A}q=typeof a=="string"
m=q?a:j
if(q){s=m
r=B.X
break A}q=t.p.b(a)
l=q?a:j
if(q){s=l
r=B.Y
break A}q=A.kC(a)
k=q?a:j
if(q){s=k
r=B.aD
break A}throw A.b(A.H("Unsupported value: "+A.q(a),j))}return new A.N(r,s)},
va(a){var s,r,q,p,o,n
if(a instanceof A.cj)return new A.N(a.a,a.b)
s=[]
r=J.aa(a)
q=r.gk(a)
p=new Uint8Array(q)
for(o=0;o<r.gk(a);++o){n=A.AU(r.i(a,o))
p[o]=n.a.a
s.push(n.b)}return new A.N(s,t.a.a(B.e.gau(p)))},
ck:function ck(a,b,c){this.c=a
this.a=b
this.b=c},
bt:function bt(a,b){this.a=a
this.b=b},
cj:function cj(a,b,c){this.a=a
this.b=b
this.c=c},
kF(){var s=0,r=A.i(t.y),q,p=2,o=[],n=[],m,l,k,j,i,h
var $async$kF=A.d(function(a,b){if(a===1){o.push(b)
s=p}for(;;)switch(s){case 0:i=v.G
if(!("indexedDB" in i)||!("FileReader" in i)){q=!1
s=1
break}m=A.P(i.indexedDB)
i=$.hJ()
i=i==null?null:A.ef(i,"drift_mock_db",null,null,!1)
s=3
return A.a(t.fP.b(i)?i:A.bK(i,t.b3),$async$kF)
case 3:l=b
p=5
s=8
return A.a(A.zE(m.open("drift_mock_db"),t.m),$async$kF)
case 8:k=b
k.close()
m.deleteDatabase("drift_mock_db")
n.push(7)
s=6
break
case 5:p=4
h=o.pop()
q=!1
n=[1]
s=6
break
n.push(7)
s=6
break
case 4:n=[2]
case 6:p=2
i=l
if(i!=null)i.a.L()
s=n.pop()
break
case 7:q=!0
s=1
break
case 1:return A.f(q,r)
case 2:return A.e(o.at(-1),r)}})
return A.h($async$kF,r)},
u4(a){return A.Dp(a)},
Dp(a){var s=0,r=A.i(t.y),q,p=2,o=[],n,m,l,k,j,i
var $async$u4=A.d(function(b,c){if(b===1){o.push(c)
s=p}for(;;)switch(s){case 0:j={}
j.a=null
p=4
n=A.P(v.G.indexedDB)
m=n.open(a,1)
m.onupgradeneeded=A.by(new A.u5(j,m))
s=7
return A.a(A.zD(m,t.m),$async$u4)
case 7:l=c
if(j.a==null)j.a=!0
l.close()
p=2
s=6
break
case 4:p=3
i=o.pop()
s=6
break
case 3:s=2
break
case 6:j=j.a
q=j===!0
s=1
break
case 1:return A.f(q,r)
case 2:return A.e(o.at(-1),r)}})
return A.h($async$u4,r)},
eS(){var s=0,r=A.i(t.k),q,p=2,o=[],n=[],m,l,k,j,i,h,g
var $async$eS=A.d(function(a,b){if(a===1){o.push(b)
s=p}for(;;)switch(s){case 0:h=A.uG()
if(h==null){q=B.J
s=1
break}j=t.m
s=3
return A.a(A.aq(h.getDirectory(),j),$async$eS)
case 3:m=b
p=5
s=8
return A.a(A.aq(m.getDirectoryHandle("drift_db",{create:!1}),j),$async$eS)
case 8:m=b
p=2
s=7
break
case 5:p=4
g=o.pop()
q=B.J
s=1
break
s=7
break
case 4:s=2
break
case 7:l=A.u([],t.s)
j=new A.bN(A.bz(A.zU(m),"stream",t.K))
p=9
case 12:s=14
return A.a(j.l(),$async$eS)
case 14:if(!b){s=13
break}k=j.gp()
if(J.z(k.kind,"directory"))J.hK(l,k.name)
s=12
break
case 13:n.push(11)
s=10
break
case 9:n=[2]
case 10:p=2
s=15
return A.a(j.u(),$async$eS)
case 15:s=n.pop()
break
case 11:q=l
s=1
break
case 1:return A.f(q,r)
case 2:return A.e(o.at(-1),r)}})
return A.h($async$eS,r)},
zD(a,b){var s=new A.l($.o,b.h("l<0>")),r=new A.L(s,b.h("L<0>")),q=t.m
A.aC(a,"success",new A.lD(r,a,b),!1,q)
A.aC(a,"error",new A.lE(r,a),!1,q)
return s},
zE(a,b){var s=new A.l($.o,b.h("l<0>")),r=new A.L(s,b.h("L<0>")),q=t.m
A.aC(a,"success",new A.lH(r,a,b),!1,q)
A.aC(a,"error",new A.lI(r,a),!1,q)
A.aC(a,"blocked",new A.lJ(r,a),!1,q)
return s},
u5:function u5(a,b){this.a=a
this.b=b},
lD:function lD(a,b,c){this.a=a
this.b=b
this.c=c},
lE:function lE(a,b){this.a=a
this.b=b},
lH:function lH(a,b,c){this.a=a
this.b=b
this.c=c},
lI:function lI(a,b){this.a=a
this.b=b},
lJ:function lJ(a,b){this.a=a
this.b=b},
nO:function nO(a,b){this.a=a
this.b=b},
fd:function fd(a,b){this.a=a
this.b=b},
cv:function cv(a,b){this.a=a
this.b=b},
d5:function d5(a,b){this.a=a
this.b=b},
bm:function bm(a,b){this.a=a
this.b=b},
r6:function r6(a){this.a=a},
ts:function ts(){},
r4:function r4(a){this.a=a},
Ct(a){var s=a.gnS()
return new A.aK(new A.tH(),s,A.p(s).h("aK<B.T,v>"))},
xf(a,b){var s=A.u([],t.kG),r=b==null?a.b:b
return new A.el(a,r,new A.hr(),new A.hr(),new A.hr(),s)},
Bo(a,b,c){var s=t.S
s=new A.ek(c,A.u([],t.ba),a.a,new A.a9(new A.l($.o,t.D),t.h),A.S(s,t.br),A.S(s,t.m))
s.hm(a)
s.kI(a,b,c)
return s},
xV(a){var s
switch(a.a){case 0:s="/database"
break
case 1:s="/database-journal"
break
default:s=null}return s},
tH:function tH(){},
hr:function hr(){this.a=null},
el:function el(a,b,c,d,e,f){var _=this
_.a=a
_.b=b
_.c=c
_.d=d
_.e=e
_.f=null
_.r=1
_.w=f},
qX:function qX(a){this.a=a},
r0:function r0(a,b){this.a=a
this.b=b},
qY:function qY(a,b){this.a=a
this.b=b},
qZ:function qZ(a){this.a=a},
r_:function r_(a,b){this.a=a
this.b=b},
ek:function ek(a,b,c,d,e,f){var _=this
_.w=a
_.x=b
_.a=c
_.b=d
_.d=_.c=null
_.e=0
_.f=e
_.r=f},
qL:function qL(a){this.a=a},
qO:function qO(a,b,c){this.a=a
this.b=b
this.c=c},
qR:function qR(a,b){this.a=a
this.b=b},
qU:function qU(a,b,c){this.a=a
this.b=b
this.c=c},
qN:function qN(a,b){this.a=a
this.b=b},
qM:function qM(a,b){this.a=a
this.b=b},
qT:function qT(a,b){this.a=a
this.b=b},
qS:function qS(a,b){this.a=a
this.b=b},
qW:function qW(a,b){this.a=a
this.b=b},
qV:function qV(a,b){this.a=a
this.b=b},
qP:function qP(a,b,c,d){var _=this
_.a=a
_.b=b
_.c=c
_.d=d},
qQ:function qQ(a,b){this.a=a
this.b=b},
qK:function qK(a){this.a=a},
ia:function ia(a,b,c,d,e,f,g){var _=this
_.a=a
_.b=b
_.c=c
_.d=d
_.e=e
_.f=f
_.r=g
_.w=1
_.Q=_.z=_.y=_.x=null},
mu:function mu(a){this.a=a},
mt:function mt(a){this.a=a},
ms:function ms(a,b){this.a=a
this.b=b},
q4:function q4(a,b,c,d,e,f){var _=this
_.a=a
_.b=b
_.c=c
_.d=0
_.e=d
_.f=0
_.w=_.r=null
_.x=e
_.y=f
_.Q=$},
q5:function q5(a,b){this.a=a
this.b=b},
q6:function q6(a,b){this.a=a
this.b=b},
q7:function q7(a){this.a=a},
BQ(){return new A.rY(A.jS(new A.rZ(),t.z))},
iD:function iD(a){this.a=a},
rY:function rY(a){this.a=null
this.b=a},
rZ:function rZ(){},
t2:function t2(a,b,c,d){var _=this
_.a=a
_.b=b
_.c=c
_.d=d},
t_:function t_(a,b){this.a=a
this.b=b},
t0:function t0(a){this.a=a},
t3:function t3(a,b){this.a=a
this.b=b},
t1:function t1(a){this.a=a},
jb:function jb(){},
jc:function jc(){},
om:function om(a,b,c){this.a=a
this.b=b
this.c=c},
bA:function bA(a){this.a=a},
oc(a,b,c){return A.AG(a,b,c,c)},
AG(a,b,c,d){var s=0,r=A.i(d),q,p=2,o=[],n=[],m,l
var $async$oc=A.d(function(e,f){if(e===1){o.push(f)
s=p}for(;;)switch(s){case 0:l=new A.fB(a)
p=3
s=6
return A.a(b.$1(l),$async$oc)
case 6:m=f
q=m
n=[1]
s=4
break
n.push(5)
s=4
break
case 3:n=[2]
case 4:p=2
l.c=!0
s=n.pop()
break
case 5:case 1:return A.f(q,r)
case 2:return A.e(o.at(-1),r)}})
return A.h($async$oc,r)},
AH(a){var s
A:{if(0===a){s=B.bB
break A}s=""+a
s=new A.hn("SAVEPOINT s"+s,"RELEASE s"+s,"ROLLBACK TO s"+s)
break A}return s},
fD(a,b,c){return A.AI(a,b,c,c)},
AI(a,b,c,d){var s=0,r=A.i(d),q,p=2,o=[],n=[],m,l
var $async$fD=A.d(function(e,f){if(e===1){o.push(f)
s=p}for(;;)switch(s){case 0:l=new A.fC(0,a)
p=3
s=6
return A.a(b.$1(l),$async$fD)
case 6:m=f
s=7
return A.a(a.e6(),$async$fD)
case 7:q=m
n=[1]
s=4
break
n.push(5)
s=4
break
case 3:n=[2]
case 4:p=2
l.c=!0
s=n.pop()
break
case 5:case 1:return A.f(q,r)
case 2:return A.e(o.at(-1),r)}})
return A.h($async$fD,r)},
jp:function jp(){},
fB:function fB(a){this.a=a
this.c=this.b=!1},
fC:function fC(a,b){var _=this
_.d=a
_.a=b
_.c=_.b=!1},
ja:function ja(){},
ok:function ok(a,b){this.a=a
this.b=b},
ol:function ol(a,b){this.a=a
this.b=b},
AV(a){return new A.I(a)},
AX(a,b,c){return A.Dd(new A.pq(),c,a,!0,b,t.d)},
AW(a){var s,r=A.bp(t.N)
for(s=0;s<1;++s)r.q(0,a[s].toLowerCase())
return new A.kl(new A.pp(r))},
Dd(a,b,c,d,e,f){return new A.bw(!1,new A.tV(e,a,c,b,!0,f),f.h("bw<0>"))},
I:function I(a){this.a=a},
pq:function pq(){},
pp:function pp(a){this.a=a},
po:function po(a){this.a=a},
tV:function tV(a,b,c,d,e,f){var _=this
_.a=a
_.b=b
_.c=c
_.d=d
_.e=e
_.f=f},
tW:function tW(a,b){this.a=a
this.b=b},
tX:function tX(a,b,c,d){var _=this
_.a=a
_.b=b
_.c=c
_.d=d},
tR:function tR(a,b,c){this.a=a
this.b=b
this.c=c},
tQ:function tQ(a,b){this.a=a
this.b=b},
tY:function tY(a,b,c,d){var _=this
_.a=a
_.b=b
_.c=c
_.d=d},
u_:function u_(a,b){this.a=a
this.b=b},
tZ:function tZ(a,b){this.a=a
this.b=b},
tS:function tS(a){this.a=a},
tT:function tT(a,b,c){this.a=a
this.b=b
this.c=c},
tU:function tU(a,b){this.a=a
this.b=b},
x_(a,b,c,d,e,f){var s
if(a==null)return c.$0()
s=A.E2(b,d,e)
a.pu(s.a,s.b)
return A.dP(c,f).J(new A.pf(a))},
E2(a,b,c){var s,r,q,p,o,n,m=t.z
m=A.S(m,m)
m.m(0,"sql",c)
s=[]
for(r=b.length,q=t.j,p=0;p<b.length;b.length===r||(0,A.a6)(b),++p){o=b[p]
A:{if(q.b(o)){n="<blob>"
break A}if(o instanceof A.az){n=o.j(0)
break A}n=o
break A}s.push(n)}m.m(0,"parameters",s)
return new A.N("sqlite_async:"+a+" "+c,m)},
pf:function pf(a){this.a=a},
eQ(a,b,c,d){return A.DP(a,b,c,d,d)},
DP(a,b,c,d,e){var s=0,r=A.i(e),q,p=2,o=[],n,m,l,k,j
var $async$eQ=A.d(function(f,g){if(f===1){o.push(g)
s=p}for(;;)switch(s){case 0:p=4
s=7
return A.a(a.eF(c?"BEGIN IMMEDIATE":"BEGIN"),$async$eQ)
case 7:s=8
return A.a(b.$1(a),$async$eQ)
case 8:n=g
s=9
return A.a(a.eF("END TRANSACTION"),$async$eQ)
case 9:q=n
s=1
break
p=2
s=6
break
case 4:p=3
k=o.pop()
p=11
s=14
return A.a(a.eF("ROLLBACK"),$async$eQ)
case 14:p=3
s=13
break
case 11:p=10
j=o.pop()
s=13
break
case 10:s=3
break
case 13:throw k
s=6
break
case 3:s=2
break
case 6:case 1:return A.f(q,r)
case 2:return A.e(o.at(-1),r)}})
return A.h($async$eQ,r)},
wZ(a){var s={},r=A.u([],t.jI),q=A.bp(t.N)
s.a=A.u([],t.bO)
return new A.bw(!0,new A.pc(new A.p7(s,r,a,new A.pd(q),new A.pa(r,q),new A.pb(q)),new A.pe(s,r)),t.cn)},
pd:function pd(a){this.a=a},
pa:function pa(a,b){this.a=a
this.b=b},
pb:function pb(a){this.a=a},
p7:function p7(a,b,c,d,e,f){var _=this
_.a=a
_.b=b
_.c=c
_.d=d
_.e=e
_.f=f},
p8:function p8(a){this.a=a},
p9:function p9(a){this.a=a},
pe:function pe(a,b){this.a=a
this.b=b},
pc:function pc(a,b){this.a=a
this.b=b},
p6:function p6(a,b){this.a=a
this.b=b},
du:function du(a,b){this.a=a
this.b=b},
kK(a,b){return A.Eh(a,b,b)},
Eh(a,b,c){var s=0,r=A.i(c),q,p=2,o=[],n,m,l,k,j,i,h
var $async$kK=A.d(function(d,e){if(d===1){o.push(e)
s=p}for(;;)switch(s){case 0:p=4
s=7
return A.a(a.$0(),$async$kK)
case 7:j=e
q=j
s=1
break
p=2
s=6
break
case 4:p=3
h=o.pop()
j=A.E(h)
if(j instanceof A.d5){n=j
m=n.b
l=null
if(m!=null){l=m
throw A.b(l)}if(B.a.W(n.a,"Database is not in a transaction"))throw A.b(A.jd(null,null,0,"Transaction rolled back by earlier statement. Cannot execute.",null,null,null))
if(B.a.W("Remote error: "+n.a,"SqliteException")){k=A.at("SqliteException\\((\\d+)\\)",!0)
j=k.iY(n.a)
j=j==null?null:j.i(0,1)
throw A.b(A.jd(null,null,A.ym(j==null?"0":j),n.a,null,null,null))}throw h}else throw h
s=6
break
case 3:s=2
break
case 6:case 1:return A.f(q,r)
case 2:return A.e(o.at(-1),r)}})
return A.h($async$kK,r)},
Cu(a,b,c){return A.im(a,new A.tI(b),c,t.fN)},
jw:function jw(a,b,c,d){var _=this
_.a=a
_.b=b
_.c=c
_.d=d},
pM:function pM(a,b){this.a=a
this.b=b},
pP:function pP(a,b){this.a=a
this.b=b},
pO:function pO(a,b){this.a=a
this.b=b},
pN:function pN(a,b){this.a=a
this.b=b},
pK:function pK(a,b,c){this.a=a
this.b=b
this.c=c},
pL:function pL(a,b,c){this.a=a
this.b=b
this.c=c},
cd:function cd(a,b,c){var _=this
_.a=a
_.b=b
_.c=c
_.d=!1},
tm:function tm(a,b,c){this.a=a
this.b=b
this.c=c},
tl:function tl(a,b,c){this.a=a
this.b=b
this.c=c},
tk:function tk(a,b,c){this.a=a
this.b=b
this.c=c},
tj:function tj(a,b,c){this.a=a
this.b=b
this.c=c},
tI:function tI(a){this.a=a},
Bm(a){var s=a.a,r=A.p(s).h("bT<1,j>")
s=A.an(new A.bT(s,new A.qE(),r),r.h("m.E"))
return{a:0,b:s}},
hZ:function hZ(a){this.b=a},
lc:function lc(){},
la:function la(){},
lb:function lb(){},
qE:function qE(){},
uQ(a,b,c){var s=A.va(c)
return{rawKind:a.b,rawSql:b,rawParameters:s.a,typeInfo:s.b}},
bQ:function bQ(a,b){this.a=a
this.b=b},
jq:function jq(a){this.a=0
this.b=a},
pl:function pl(){},
pm:function pm(a,b){this.a=a
this.b=b},
pn:function pn(a,b,c){this.a=a
this.b=b
this.c=c},
pT(a){var s=A.BQ()
return new A.pS(s,a)},
pS:function pS(a,b){this.a=a
this.b=b},
pU:function pU(a,b,c){this.a=a
this.b=b
this.c=c},
pW:function pW(a){this.a=a},
pV:function pV(){},
fh:function fh(a){this.a=a},
Bp(){return new A.em()},
kZ:function kZ(){},
hT:function hT(a,b,c,d){var _=this
_.a=a
_.b=b
_.c=c
_.d=null
_.e=d},
l_:function l_(a){this.a=a},
l0:function l0(a,b){this.a=a
this.b=b},
l1:function l1(a,b,c){this.a=a
this.b=b
this.c=c},
em:function em(){this.a=!1
this.b=null},
jh:function jh(a,b,c){this.c=a
this.a=b
this.b=c},
oT:function oT(a,b){var _=this
_.a=a
_.b=b
_.c=0
_.e=_.d=null},
ea:function ea(){},
jX:function jX(){},
bd:function bd(a,b){this.a=a
this.b=b},
aC(a,b,c,d,e){var s
if(c==null)s=null
else{s=A.yc(new A.rb(c),t.m)
s=s==null?null:A.by(s)}s=new A.er(a,b,s,!1,e.h("er<0>"))
s.fo()
return s},
yc(a,b){var s=$.o
if(s===B.f)return a
return s.iH(a,b)},
uR:function uR(a,b){this.a=a
this.$ti=b},
eq:function eq(a,b,c,d){var _=this
_.a=a
_.b=b
_.c=c
_.$ti=d},
er:function er(a,b,c,d,e){var _=this
_.a=0
_.b=a
_.c=b
_.d=c
_.e=d
_.$ti=e},
rb:function rb(a){this.a=a},
rc:function rc(a){this.a=a},
pX(a){var s=0,r=A.i(t.m1),q,p,o,n,m
var $async$pX=A.d(function(b,c){if(b===1)return A.e(c,r)
for(;;)switch(s){case 0:o=new A.jq(A.S(t.N,t.ao))
s=3
return A.a(A.zL(B.b4,v.G.location.href,B.b1,o.gnL()).fz(new A.N(a.b,a.a)),$async$pX)
case 3:n=c
m=a.c
A:{p=null
if(m!=null){p=A.pT(m)
break A}break A}q=new A.jw(n,p,!1,o.oF(n))
s=1
break
case 1:return A.f(q,r)}})
return A.h($async$pX,r)},
yC(a){return v.mangledGlobalNames[a]},
E1(a){if(typeof dartPrint=="function"){dartPrint(a)
return}if(typeof console=="object"&&typeof console.log!="undefined"){console.log(a)
return}if(typeof print=="function"){print(a)
return}throw"Unable to print message: "+String(a)},
A9(a,b){return b in a},
uY(a,b,c,d,e,f){var s
if(c==null)return a[b]()
else if(d==null)return a[b](c)
else if(e==null)return a[b](c,d)
else{s=a[b](c,d,e)
return s}},
wr(a,b){return b in a},
DG(a,b,c,d){var s,r,q,p,o,n=A.S(d,c.h("t<0>"))
for(s=c.h("w<0>"),r=0;r<1;++r){q=a[r]
p=b.$1(q)
o=n.i(0,p)
if(o==null){o=A.u([],s)
n.m(0,p,o)
p=o}else p=o
J.hK(p,q)}return n},
wq(a,b){var s,r=A.bp(b)
for(s=a.a,s=new A.b0(s,s.r,s.e);s.l();)r.a7(0,s.d)
return r},
vM(a){var s,r=a.c.a.i(0,"charset")
if(a.a==="application"&&a.b==="json"&&r==null)return B.l
if(r!=null){s=A.wh(r)
if(s==null)s=B.k}else s=B.k
return s},
yB(a){return a},
yA(a){return new A.cN(a)},
Eg(a,b,c){var s,r,q,p
try{q=c.$0()
return q}catch(p){q=A.E(p)
if(q instanceof A.e4){s=q
throw A.b(A.AL("Invalid "+a+": "+s.a,s.b,s.gdD()))}else if(t.lW.b(q)){r=q
throw A.b(A.ai("Invalid "+a+' "'+b+'": '+r.gjc(),r.gdD(),r.ga9()))}else throw p}},
yi(){var s,r,q,p,o=null
try{o=A.vc()}catch(s){if(t.L.b(A.E(s))){r=$.tF
if(r!=null)return r
throw s}else throw s}if(J.z(o,$.xT)){r=$.tF
r.toString
return r}$.xT=o
if($.vU()===$.hI())r=$.tF=o.dq(".").j(0)
else{q=o.h3()
p=q.length-1
r=$.tF=p===0?q:B.a.t(q,0,p)}return r},
yn(a){var s
if(!(a>=65&&a<=90))s=a>=97&&a<=122
else s=!0
return s},
yj(a,b){var s,r,q=null,p=a.length,o=b+2
if(p<o)return q
if(!A.yn(a.charCodeAt(b)))return q
s=b+1
if(a.charCodeAt(s)!==58){r=b+4
if(p<r)return q
if(B.a.t(a,s,r).toLowerCase()!=="%3a")return q
b=o}s=b+2
if(p===s)return s
if(a.charCodeAt(s)!==47)return q
return b+3},
DD(a){if(B.a.K(a,"ps_data_local__"))return B.a.a0(a,15)
else if(B.a.K(a,"ps_data__"))return B.a.a0(a,9)
else return null},
A0(a){var s=t.N
return t.f.a(B.h.aI(a.h)).bl(0,s,s)},
DQ(a){var s,r,q,p
if(a.gk(0)===0)return!0
s=a.gah(0)
for(r=A.bI(a,1,null,a.$ti.h("X.E")),q=r.$ti,r=new A.as(r,r.gk(0),q.h("as<X.E>")),q=q.h("X.E");r.l();){p=r.d
if(!J.z(p==null?q.a(p):p,s))return!1}return!0},
E3(a,b){var s=B.c.c7(a,null)
if(s<0)throw A.b(A.H(A.q(a)+" contains no null elements.",null))
a[s]=b},
yv(a,b){var s=B.c.c7(a,b)
if(s<0)throw A.b(A.H(A.q(a)+" contains no elements matching "+b.j(0)+".",null))
a[s]=null},
Dv(a,b){var s,r,q,p
for(s=new A.bn(a),r=t.V,s=new A.as(s,s.gk(0),r.h("as<y.E>")),r=r.h("y.E"),q=0;s.l();){p=s.d
if((p==null?r.a(p):p)===b)++q}return q},
u9(a,b,c){var s,r,q
if(b.length===0)for(s=0;;){r=B.a.bn(a,"\n",s)
if(r===-1)return a.length-s>=c?s:null
if(r-s>=c)return s
s=r+1}r=B.a.c7(a,b)
while(r!==-1){q=r===0?0:B.a.eg(a,"\n",r-1)+1
if(c===r-q)return q
r=B.a.bn(a,b,r+1)}return null},
vL(a,b,c,d,e,f){var s,r=b.a,q=b.b,p=r.d,o=p.sqlite3_extended_errcode(q),n=p.sqlite3_error_offset(q)
A:{if(n<0){n=null
break A}break A}s=a.a
return new A.d9(A.eh(r.b,p.sqlite3_errmsg(q)),A.eh(s.b,s.d.sqlite3_errstr(o))+" (code "+A.q(o)+")",c,n,d,e,f)},
vS(a,b,c,d,e){throw A.b(A.vL(a.a,a.b,b,c,d,e))},
wn(a,b){var s,r
for(s=b,r=0;r<16;++r)s+=A.aQ("abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ012346789".charCodeAt(a.ek(61)))
return s.charCodeAt(0)==0?s:s},
nX(a){var s=0,r=A.i(t.lo),q
var $async$nX=A.d(function(b,c){if(b===1)return A.e(c,r)
for(;;)switch(s){case 0:s=3
return A.a(A.aq(a.arrayBuffer(),t.a),$async$nX)
case 3:q=c
s=1
break
case 1:return A.f(q,r)}})
return A.h($async$nX,r)},
cH(){var s=0,r=A.i(t.kO),q,p=2,o=[],n=[],m,l,k,j,i,h,g,f,e,d,c,b,a
var $async$cH=A.d(function(a0,a1){if(a0===1){o.push(a1)
s=p}for(;;)switch(s){case 0:b=A.uG()
if(b==null){q=B.N
s=1
break}m=null
l=null
k=null
j=null
i=!1
p=4
d=$.hJ()
d=d==null?null:A.ef(d,"_drift_feature_detection",null,null,!1)
s=7
return A.a(t.fP.b(d)?d:A.bK(d,t.b3),$async$cH)
case 7:j=a1
d=t.m
s=8
return A.a(A.aq(b.getDirectory(),d),$async$cH)
case 8:m=a1
s=9
return A.a(A.aq(m.getFileHandle("_drift_feature_detection",{create:!0}),d),$async$cH)
case 9:l=a1
s=10
return A.a(A.hG(l),$async$cH)
case 10:h=a1
g=null
f=null
g=h.a
f=h.b
i=g
k=f
e=A.uY(k,"getSize",null,null,null,null)
s=typeof e==="object"?11:12
break
case 11:s=13
return A.a(A.aq(A.P(e),t.X),$async$cH)
case 13:q=B.N
n=[1]
s=5
break
case 12:g=i
q=new A.hl(!0,g)
n=[1]
s=5
break
n.push(6)
s=5
break
case 4:p=3
a=o.pop()
q=B.N
n=[1]
s=5
break
n.push(6)
s=5
break
case 3:n=[2]
case 5:p=2
g=j
if(g!=null)g.a.L()
if(k!=null)k.close()
s=m!=null&&l!=null?14:15
break
case 14:s=16
return A.a(A.aq(m.removeEntry("_drift_feature_detection",{recursive:!1}),t.X),$async$cH)
case 16:case 15:s=n.pop()
break
case 6:case 1:return A.f(q,r)
case 2:return A.e(o.at(-1),r)}})
return A.h($async$cH,r)},
hG(a){return A.De(a)},
De(a){var s=0,r=A.i(t.mk),q,p=2,o=[],n,m,l,k,j,i
var $async$hG=A.d(function(b,c){if(b===1){o.push(c)
s=p}for(;;)switch(s){case 0:j=null
p=4
l=t.m
s=7
return A.a(A.aq(a.createSyncAccessHandle({mode:"readwrite-unsafe"}),l),$async$hG)
case 7:j=c
s=8
return A.a(A.aq(a.createSyncAccessHandle({mode:"readwrite-unsafe"}),l),$async$hG)
case 8:n=c
n.close()
l=j
q=new A.N(!0,l)
s=1
break
p=2
s=6
break
case 4:p=3
i=o.pop()
l=j
if(l!=null)l.close()
s=9
return A.a(A.aq(a.createSyncAccessHandle(),t.m),$async$hG)
case 9:m=c
q=new A.N(!1,m)
s=1
break
s=6
break
case 3:s=2
break
case 6:case 1:return A.f(q,r)
case 2:return A.e(o.at(-1),r)}})
return A.h($async$hG,r)}},B={}
var w=[A,J,B]
var $={}
A.v_.prototype={}
J.W.prototype={
D(a,b){return a===b},
gv(a){return A.e_(a)},
j(a){return"Instance of '"+A.iU(a)+"'"},
ga4(a){return A.bj(A.vE(this))}}
J.it.prototype={
j(a){return String(a)},
gv(a){return a?519018:218159},
ga4(a){return A.bj(t.y)},
$ia_:1,
$iG:1}
J.dR.prototype={
D(a,b){return null==b},
j(a){return"null"},
gv(a){return 0},
$ia_:1,
$iD:1}
J.ag.prototype={$iv:1}
J.cn.prototype={
gv(a){return 0},
ga4(a){return B.bM},
j(a){return String(a)}}
J.iS.prototype={}
J.dd.prototype={}
J.aX.prototype={
j(a){var s=a[$.yG()]
if(s==null)s=a[$.dD()]
if(s==null)return this.kn(a)
return"JavaScript function for "+J.bb(s)}}
J.aM.prototype={
gv(a){return 0},
j(a){return String(a)}}
J.cX.prototype={
gv(a){return 0},
j(a){return String(a)}}
J.w.prototype={
e5(a,b){return new A.ae(a,A.a5(a).h("@<1>").I(b).h("ae<1,2>"))},
q(a,b){a.$flags&1&&A.A(a,29)
a.push(b)},
ep(a,b){var s
a.$flags&1&&A.A(a,"removeAt",1)
s=a.length
if(b>=s)throw A.b(A.nW(b,null))
return a.splice(b,1)[0]},
nU(a,b,c){var s
a.$flags&1&&A.A(a,"insert",2)
s=a.length
if(b>s)throw A.b(A.nW(b,null))
a.splice(b,0,c)},
fO(a,b,c){var s,r
a.$flags&1&&A.A(a,"insertAll",2)
A.wM(b,0,a.length,"index")
if(!t.O.b(c))c=J.zq(c)
s=J.aL(c)
a.length=a.length+s
r=b+s
this.R(a,r,a.length,a,b)
this.aj(a,b,r,c)},
jo(a){a.$flags&1&&A.A(a,"removeLast",1)
if(a.length===0)throw A.b(A.kH(a,-1))
return a.pop()},
H(a,b){var s
a.$flags&1&&A.A(a,"remove",1)
for(s=0;s<a.length;++s)if(J.z(a[s],b)){a.splice(s,1)
return!0}return!1},
lX(a,b,c){var s,r,q,p=[],o=a.length
for(s=0;s<o;++s){r=a[s]
if(!b.$1(r))p.push(r)
if(a.length!==o)throw A.b(A.am(a))}q=p.length
if(q===o)return
this.sk(a,q)
for(s=0;s<p.length;++s)a[s]=p[s]},
a7(a,b){var s
a.$flags&1&&A.A(a,"addAll",2)
if(Array.isArray(b)){this.kQ(a,b)
return}for(s=J.a0(b);s.l();)a.push(s.gp())},
kQ(a,b){var s,r=b.length
if(r===0)return
if(a===b)throw A.b(A.am(a))
for(s=0;s<r;++s)a.push(b[s])},
aF(a){a.$flags&1&&A.A(a,"clear","clear")
a.length=0},
b9(a,b,c){return new A.a8(a,b,A.a5(a).h("@<1>").I(c).h("a8<1,2>"))},
bp(a,b){var s,r=A.b1(a.length,"",!1,t.N)
for(s=0;s<a.length;++s)r[s]=A.q(a[s])
return r.join(b)},
bO(a,b){return A.bI(a,0,A.bz(b,"count",t.S),A.a5(a).c)},
aT(a,b){return A.bI(a,b,null,A.a5(a).c)},
iZ(a,b){var s,r,q=a.length
for(s=0;s<q;++s){r=a[s]
if(b.$1(r))return r
if(a.length!==q)throw A.b(A.am(a))}throw A.b(A.bV())},
X(a,b){return a[b]},
gah(a){if(a.length>0)return a[0]
throw A.b(A.bV())},
gaP(a){var s=a.length
if(s>0)return a[s-1]
throw A.b(A.bV())},
R(a,b,c,d,e){var s,r,q,p,o
a.$flags&2&&A.A(a,5)
A.aN(b,c,a.length)
s=c-b
if(s===0)return
A.aH(e,"skipCount")
if(t.j.b(d)){r=d
q=e}else{r=J.kS(d,e).ca(0,!1)
q=0}p=J.aa(r)
if(q+s>p.gk(r))throw A.b(A.wp())
if(q<b)for(o=s-1;o>=0;--o)a[b+o]=p.i(r,q+o)
else for(o=0;o<s;++o)a[b+o]=p.i(r,q+o)},
aj(a,b,c,d){return this.R(a,b,c,d,0)},
cL(a,b){var s,r,q,p,o
a.$flags&2&&A.A(a,"sort")
s=a.length
if(s<2)return
if(b==null)b=J.CC()
if(s===2){r=a[0]
q=a[1]
if(b.$2(r,q)>0){a[0]=q
a[1]=r}return}p=0
if(A.a5(a).c.b(null))for(o=0;o<a.length;++o)if(a[o]===void 0){a[o]=null;++p}a.sort(A.dz(b,2))
if(p>0)this.lY(a,p)},
kg(a){return this.cL(a,null)},
lY(a,b){var s,r=a.length
for(;s=r-1,r>0;r=s)if(a[s]===null){a[s]=void 0;--b
if(b===0)break}},
c7(a,b){var s,r=a.length
if(0>=r)return-1
for(s=0;s<r;++s)if(J.z(a[s],b))return s
return-1},
cz(a,b){var s,r=a.length,q=r-1
if(q<0)return-1
q<r
for(s=q;s>=0;--s)if(J.z(a[s],b))return s
return-1},
W(a,b){var s
for(s=0;s<a.length;++s)if(J.z(a[s],b))return!0
return!1},
gE(a){return a.length===0},
gaO(a){return a.length!==0},
j(a){return A.nn(a,"[","]")},
ca(a,b){var s=A.u(a.slice(0),A.a5(a))
return s},
jt(a){return this.ca(a,!0)},
gA(a){return new J.dF(a,a.length,A.a5(a).h("dF<1>"))},
gv(a){return A.e_(a)},
gk(a){return a.length},
sk(a,b){a.$flags&1&&A.A(a,"set length","change the length of")
if(b<0)throw A.b(A.ab(b,0,null,"newLength",null))
if(b>a.length)A.a5(a).c.a(null)
a.length=b},
i(a,b){if(!(b>=0&&b<a.length))throw A.b(A.kH(a,b))
return a[b]},
m(a,b,c){a.$flags&2&&A.A(a)
if(!(b>=0&&b<a.length))throw A.b(A.kH(a,b))
a[b]=c},
nT(a,b){var s
if(0>=a.length)return-1
for(s=0;s<a.length;++s)if(b.$1(a[s]))return s
return-1},
ga4(a){return A.bj(A.a5(a))},
$iaE:1,
$ix:1,
$im:1,
$it:1}
J.is.prototype={
oD(a){var s,r,q
if(!Array.isArray(a))return null
s=a.$flags|0
if((s&4)!==0)r="const, "
else if((s&2)!==0)r="unmodifiable, "
else r=(s&1)!==0?"fixed, ":""
q="Instance of '"+A.iU(a)+"'"
if(r==="")return q
return q+" ("+r+"length: "+a.length+")"}}
J.no.prototype={}
J.dF.prototype={
gp(){var s=this.d
return s==null?this.$ti.c.a(s):s},
l(){var s,r=this,q=r.a,p=q.length
if(r.b!==p)throw A.b(A.a6(q))
s=r.c
if(s>=p){r.d=null
return!1}r.d=q[s]
r.c=s+1
return!0}}
J.dS.prototype={
a_(a,b){var s
if(a<b)return-1
else if(a>b)return 1
else if(a===b){if(a===0){s=this.gfR(b)
if(this.gfR(a)===s)return 0
if(this.gfR(a))return-1
return 1}return 0}else if(isNaN(a)){if(isNaN(b))return 0
return 1}else return-1},
gfR(a){return a===0?1/a<0:a<0},
mG(a){var s,r
if(a>=0){if(a<=2147483647){s=a|0
return a===s?s:s+1}}else if(a>=-2147483648)return a|0
r=Math.ceil(a)
if(isFinite(r))return r
throw A.b(A.Q(""+a+".ceil()"))},
mH(a,b,c){if(B.b.a_(b,c)>0)throw A.b(A.dy(b))
if(this.a_(a,b)<0)return b
if(this.a_(a,c)>0)return c
return a},
oB(a,b){var s,r,q,p
if(b<2||b>36)throw A.b(A.ab(b,2,36,"radix",null))
s=a.toString(b)
if(s.charCodeAt(s.length-1)!==41)return s
r=/^([\da-z]+)(?:\.([\da-z]+))?\(e\+(\d+)\)$/.exec(s)
if(r==null)A.r(A.Q("Unexpected toString result: "+s))
s=r[1]
q=+r[3]
p=r[2]
if(p!=null){s+=p
q-=p.length}return s+B.a.aL("0",q)},
j(a){if(a===0&&1/a<0)return"-0.0"
else return""+a},
gv(a){var s,r,q,p,o=a|0
if(a===o)return o&536870911
s=Math.abs(a)
r=Math.log(s)/0.6931471805599453|0
q=Math.pow(2,r)
p=s<1?s/q:q/s
return((p*9007199254740992|0)+(p*3542243181176521|0))*599197+r*1259&536870911},
dw(a,b){return a+b},
aS(a,b){var s=a%b
if(s===0)return 0
if(s>0)return s
return s+b},
ky(a,b){if((a|0)===a)if(b>=1||b<-1)return a/b|0
return this.il(a,b)},
U(a,b){return(a|0)===a?a/b|0:this.il(a,b)},
il(a,b){var s=a/b
if(s>=-2147483648&&s<=2147483647)return s|0
if(s>0){if(s!==1/0)return Math.floor(s)}else if(s>-1/0)return Math.ceil(s)
throw A.b(A.Q("Result of truncating division is "+A.q(s)+": "+A.q(a)+" ~/ "+b))},
cJ(a,b){if(b<0)throw A.b(A.dy(b))
return b>31?0:a<<b>>>0},
cK(a,b){var s
if(b<0)throw A.b(A.dy(b))
if(a>0)s=this.fm(a,b)
else{s=b>31?31:b
s=a>>s>>>0}return s},
a2(a,b){var s
if(a>0)s=this.fm(a,b)
else{s=b>31?31:b
s=a>>s>>>0}return s},
mb(a,b){if(0>b)throw A.b(A.dy(b))
return this.fm(a,b)},
fm(a,b){return b>31?0:a>>>b},
k8(a,b){return a>b},
ga4(a){return A.bj(t.q)},
$ia7:1,
$iY:1}
J.fk.prototype={
giI(a){var s,r=a<0?-a-1:a,q=r
for(s=32;q>=4294967296;){q=this.U(q,4294967296)
s+=32}return s-Math.clz32(q)},
ga4(a){return A.bj(t.S)},
$ia_:1,
$ic:1}
J.iu.prototype={
ga4(a){return A.bj(t.i)},
$ia_:1}
J.cm.prototype={
fv(a,b,c){var s=b.length
if(c>s)throw A.b(A.ab(c,0,s,null,null))
return new A.kn(b,a,c)},
e1(a,b){return this.fv(a,b,0)},
cB(a,b,c){var s,r,q=null
if(c<0||c>b.length)throw A.b(A.ab(c,0,b.length,q,q))
s=a.length
if(c+s>b.length)return q
for(r=0;r<s;++r)if(b.charCodeAt(c+r)!==a.charCodeAt(r))return q
return new A.fI(c,a)},
bG(a,b){var s=b.length,r=a.length
if(s>r)return!1
return b===this.a0(a,r-s)},
dE(a,b){var s=A.u(a.split(b),t.s)
return s},
c9(a,b,c,d){var s=A.aN(b,c,a.length)
return A.yy(a,b,s,d)},
S(a,b,c){var s
if(c<0||c>a.length)throw A.b(A.ab(c,0,a.length,null,null))
s=c+b.length
if(s>a.length)return!1
return b===a.substring(c,s)},
K(a,b){return this.S(a,b,0)},
t(a,b,c){return a.substring(b,A.aN(b,c,a.length))},
a0(a,b){return this.t(a,b,null)},
aL(a,b){var s,r
if(0>=b)return""
if(b===1||a.length===0)return a
if(b!==b>>>0)throw A.b(B.aY)
for(s=a,r="";;){if((b&1)===1)r=s+r
b=b>>>1
if(b===0)break
s+=s}return r},
oi(a,b,c){var s=b-a.length
if(s<=0)return a
return this.aL(c,s)+a},
oj(a,b){var s=b-a.length
if(s<=0)return a
return a+this.aL(" ",s)},
bn(a,b,c){var s
if(c<0||c>a.length)throw A.b(A.ab(c,0,a.length,null,null))
s=a.indexOf(b,c)
return s},
c7(a,b){return this.bn(a,b,0)},
eg(a,b,c){var s,r
if(c==null)c=a.length
else if(c<0||c>a.length)throw A.b(A.ab(c,0,a.length,null,null))
s=b.length
r=a.length
if(c+s>r)c=r-s
return a.lastIndexOf(b,c)},
cz(a,b){return this.eg(a,b,null)},
W(a,b){return A.Ea(a,b,0)},
a_(a,b){var s
if(a===b)s=0
else s=a<b?-1:1
return s},
j(a){return a},
gv(a){var s,r,q
for(s=a.length,r=0,q=0;q<s;++q){r=r+a.charCodeAt(q)&536870911
r=r+((r&524287)<<10)&536870911
r^=r>>6}r=r+((r&67108863)<<3)&536870911
r^=r>>11
return r+((r&16383)<<15)&536870911},
ga4(a){return A.bj(t.N)},
gk(a){return a.length},
i(a,b){if(!(b>=0&&b<a.length))throw A.b(A.kH(a,b))
return a[b]},
$iaE:1,
$ia_:1,
$ia7:1,
$ij:1}
A.cQ.prototype={
gaw(){return this.a.gaw()},
B(a,b,c,d){var s=this.a.bq(null,b,c),r=new A.dG(s,$.o,this.$ti.h("dG<1,2>"))
s.bt(r.gkN())
r.bt(a)
r.dj(d)
return r},
O(a){return this.B(a,null,null,null)},
az(a,b,c){return this.B(a,null,b,c)},
bq(a,b,c){return this.B(a,b,c,null)}}
A.dG.prototype={
u(){return this.a.u()},
bt(a){var s
if(a==null)s=null
else{s=this.b
s=s.c0(s,a,t.z,this.$ti.y[1])}this.c=s},
dj(a){var s,r=this
r.a.dj(a)
if(a==null)r.d=null
else if(t.r.b(a)){s=r.b
r.d=s.cV(s,a,t.z,t.K,t.l)}else if(t.i6.b(a)){s=r.b
r.d=s.c0(s,a,t.z,t.K)}else throw A.b(A.H(u.y,null))},
kO(a){var s,r,q,p,o,n,m=this,l=m.c
if(l==null)return
s=null
try{s=m.$ti.y[1].a(a)}catch(o){r=A.E(o)
q=A.M(o)
p=m.d
if(p==null){l=m.b
l.bg(l,r,q)}else{l=t.K
n=m.b
if(t.r.b(p))n.jr(p,r,q,l,t.l)
else n.ds(t.i6.a(p),r,l)}return}m.b.ds(l,s,m.$ti.y[1])},
aJ(a){this.a.aJ(a)},
ai(){return this.aJ(null)},
am(){this.a.am()},
$iac:1}
A.cz.prototype={
gA(a){return new A.i2(J.a0(this.gb6()),A.p(this).h("i2<1,2>"))},
gk(a){return J.aL(this.gb6())},
gE(a){return J.kR(this.gb6())},
gaO(a){return J.zk(this.gb6())},
aT(a,b){var s=A.p(this)
return A.i1(J.kS(this.gb6(),b),s.c,s.y[1])},
bO(a,b){var s=A.p(this)
return A.i1(J.w4(this.gb6(),b),s.c,s.y[1])},
X(a,b){return A.p(this).y[1].a(J.kQ(this.gb6(),b))},
W(a,b){return J.w1(this.gb6(),b)},
j(a){return J.bb(this.gb6())}}
A.i2.prototype={
l(){return this.a.l()},
gp(){return this.$ti.y[1].a(this.a.gp())}}
A.cO.prototype={
gb6(){return this.a}}
A.h5.prototype={$ix:1}
A.h_.prototype={
i(a,b){return this.$ti.y[1].a(J.eU(this.a,b))},
m(a,b,c){J.kP(this.a,b,this.$ti.c.a(c))},
sk(a,b){J.zn(this.a,b)},
q(a,b){J.hK(this.a,this.$ti.c.a(b))},
cL(a,b){var s=b==null?null:new A.qI(this,b)
J.w3(this.a,s)},
R(a,b,c,d,e){var s=this.$ti
J.zo(this.a,b,c,A.i1(d,s.y[1],s.c),e)},
aj(a,b,c,d){return this.R(0,b,c,d,0)},
$ix:1,
$it:1}
A.qI.prototype={
$2(a,b){var s=this.a.$ti.y[1]
return this.b.$2(s.a(a),s.a(b))},
$S(){return this.a.$ti.h("c(1,1)")}}
A.ae.prototype={
e5(a,b){return new A.ae(this.a,this.$ti.h("@<1>").I(b).h("ae<1,2>"))},
gb6(){return this.a}}
A.cP.prototype={
bl(a,b,c){return new A.cP(this.a,this.$ti.h("@<1,2>").I(b).I(c).h("cP<1,2,3,4>"))},
F(a){return this.a.F(a)},
i(a,b){return this.$ti.h("4?").a(this.a.i(0,b))},
ad(a,b){this.a.ad(0,new A.lv(this,b))},
ga3(){var s=this.$ti
return A.i1(this.a.ga3(),s.c,s.y[2])},
gk(a){var s=this.a
return s.gk(s)},
gE(a){var s=this.a
return s.gE(s)},
gbm(){var s=this.a.gbm()
return s.b9(s,new A.lu(this),this.$ti.h("K<3,4>"))}}
A.lv.prototype={
$2(a,b){var s=this.a.$ti
this.b.$2(s.y[2].a(a),s.y[3].a(b))},
$S(){return this.a.$ti.h("~(1,2)")}}
A.lu.prototype={
$1(a){var s=this.a.$ti
return new A.K(s.y[2].a(a.a),s.y[3].a(a.b),s.h("K<3,4>"))},
$S(){return this.a.$ti.h("K<3,4>(K<1,2>)")}}
A.cZ.prototype={
j(a){return"LateInitializationError: "+this.a}}
A.bn.prototype={
gk(a){return this.a.length},
i(a,b){return this.a.charCodeAt(b)}}
A.uw.prototype={
$0(){return A.mM(null,t.H)},
$S:3}
A.od.prototype={}
A.x.prototype={}
A.X.prototype={
gA(a){var s=this
return new A.as(s,s.gk(s),A.p(s).h("as<X.E>"))},
gE(a){return this.gk(this)===0},
gah(a){if(this.gk(this)===0)throw A.b(A.bV())
return this.X(0,0)},
W(a,b){var s,r=this,q=r.gk(r)
for(s=0;s<q;++s){if(J.z(r.X(0,s),b))return!0
if(q!==r.gk(r))throw A.b(A.am(r))}return!1},
bp(a,b){var s,r,q,p=this,o=p.gk(p)
if(b.length!==0){if(o===0)return""
s=A.q(p.X(0,0))
if(o!==p.gk(p))throw A.b(A.am(p))
for(r=s,q=1;q<o;++q){r=r+b+A.q(p.X(0,q))
if(o!==p.gk(p))throw A.b(A.am(p))}return r.charCodeAt(0)==0?r:r}else{for(q=0,r="";q<o;++q){r+=A.q(p.X(0,q))
if(o!==p.gk(p))throw A.b(A.am(p))}return r.charCodeAt(0)==0?r:r}},
nX(a){return this.bp(0,"")},
b9(a,b,c){return new A.a8(this,b,A.p(this).h("@<X.E>").I(c).h("a8<1,2>"))},
oq(a,b){var s,r,q=this,p=q.gk(q)
if(p===0)throw A.b(A.bV())
s=q.X(0,0)
for(r=1;r<p;++r){s=b.$2(s,q.X(0,r))
if(p!==q.gk(q))throw A.b(A.am(q))}return s},
aT(a,b){return A.bI(this,b,null,A.p(this).h("X.E"))},
bO(a,b){return A.bI(this,0,A.bz(b,"count",t.S),A.p(this).h("X.E"))},
dt(a){var s,r=this,q=A.v2(A.p(r).h("X.E"))
for(s=0;s<r.gk(r);++s)q.q(0,r.X(0,s))
return q}}
A.da.prototype={
kD(a,b,c,d){var s,r=this.b
A.aH(r,"start")
s=this.c
if(s!=null){A.aH(s,"end")
if(r>s)throw A.b(A.ab(r,0,s,"start",null))}},
gl9(){var s=J.aL(this.a),r=this.c
if(r==null||r>s)return s
return r},
gmd(){var s=J.aL(this.a),r=this.b
if(r>s)return s
return r},
gk(a){var s,r=J.aL(this.a),q=this.b
if(q>=r)return 0
s=this.c
if(s==null||s>=r)return r-q
return s-q},
X(a,b){var s=this,r=s.gmd()+b
if(b<0||r>=s.gl9())throw A.b(A.ip(b,s.gk(0),s,null,"index"))
return J.kQ(s.a,r)},
aT(a,b){var s,r,q=this
A.aH(b,"count")
s=q.b+b
r=q.c
if(r!=null&&s>=r)return new A.cV(q.$ti.h("cV<1>"))
return A.bI(q.a,s,r,q.$ti.c)},
bO(a,b){var s,r,q,p=this
A.aH(b,"count")
s=p.c
r=p.b
if(s==null)return A.bI(p.a,r,B.b.dw(r,b),p.$ti.c)
else{q=B.b.dw(r,b)
if(s<q)return p
return A.bI(p.a,r,q,p.$ti.c)}},
ca(a,b){var s,r,q,p=this,o=p.b,n=p.a,m=J.aa(n),l=m.gk(n),k=p.c
if(k!=null&&k<l)l=k
s=l-o
if(s<=0){n=p.$ti.c
return b?J.uX(0,n):J.uW(0,n)}r=A.b1(s,m.X(n,o),b,p.$ti.c)
for(q=1;q<s;++q){r[q]=m.X(n,o+q)
if(m.gk(n)<l)throw A.b(A.am(p))}return r}}
A.as.prototype={
gp(){var s=this.d
return s==null?this.$ti.c.a(s):s},
l(){var s,r=this,q=r.a,p=J.aa(q),o=p.gk(q)
if(r.b!==o)throw A.b(A.am(q))
s=r.c
if(s>=o){r.d=null
return!1}r.d=p.X(q,s);++r.c
return!0}}
A.bX.prototype={
gA(a){return new A.cp(J.a0(this.a),this.b,A.p(this).h("cp<1,2>"))},
gk(a){return J.aL(this.a)},
gE(a){return J.kR(this.a)},
X(a,b){return this.b.$1(J.kQ(this.a,b))}}
A.bT.prototype={$ix:1}
A.cp.prototype={
l(){var s=this,r=s.b
if(r.l()){s.a=s.c.$1(r.gp())
return!0}s.a=null
return!1},
gp(){var s=this.a
return s==null?this.$ti.y[1].a(s):s}}
A.a8.prototype={
gk(a){return J.aL(this.a)},
X(a,b){return this.b.$1(J.kQ(this.a,b))}}
A.c6.prototype={
gA(a){return new A.eg(J.a0(this.a),this.b)},
b9(a,b,c){return new A.bX(this,b,this.$ti.h("@<1>").I(c).h("bX<1,2>"))}}
A.eg.prototype={
l(){var s,r
for(s=this.a,r=this.b;s.l();)if(r.$1(s.gp()))return!0
return!1},
gp(){return this.a.gp()}}
A.fb.prototype={
gA(a){return new A.ih(J.a0(this.a),this.b,B.a1,this.$ti.h("ih<1,2>"))}}
A.ih.prototype={
gp(){var s=this.d
return s==null?this.$ti.y[1].a(s):s},
l(){var s,r,q=this,p=q.c
if(p==null)return!1
for(s=q.a,r=q.b;!p.l();){q.d=null
if(s.l()){q.c=null
p=J.a0(r.$1(s.gp()))
q.c=p}else return!1}q.d=q.c.gp()
return!0}}
A.dc.prototype={
gA(a){var s=this.a
return new A.ji(s.gA(s),this.b,A.p(this).h("ji<1>"))}}
A.f9.prototype={
gk(a){var s=this.a,r=s.gk(s)
s=this.b
if(B.b.k8(r,s))return s
return r},
$ix:1}
A.ji.prototype={
l(){if(--this.b>=0)return this.a.l()
this.b=-1
return!1},
gp(){if(this.b<0){this.$ti.c.a(null)
return null}return this.a.gp()}}
A.c0.prototype={
aT(a,b){A.hN(b,"count")
A.aH(b,"count")
return new A.c0(this.a,this.b+b,A.p(this).h("c0<1>"))},
gA(a){var s=this.a
return new A.j3(s.gA(s),this.b)}}
A.dM.prototype={
gk(a){var s=this.a,r=s.gk(s)-this.b
if(r>=0)return r
return 0},
aT(a,b){A.hN(b,"count")
A.aH(b,"count")
return new A.dM(this.a,this.b+b,this.$ti)},
$ix:1}
A.j3.prototype={
l(){var s,r
for(s=this.a,r=0;r<this.b;++r)s.l()
this.b=0
return s.l()},
gp(){return this.a.gp()}}
A.cV.prototype={
gA(a){return B.a1},
gE(a){return!0},
gk(a){return 0},
X(a,b){throw A.b(A.ab(b,0,0,"index",null))},
W(a,b){return!1},
b9(a,b,c){return new A.cV(c.h("cV<0>"))},
aT(a,b){A.aH(b,"count")
return this},
bO(a,b){A.aH(b,"count")
return this},
ca(a,b){var s=this.$ti.c
return b?J.uX(0,s):J.uW(0,s)}}
A.ic.prototype={
l(){return!1},
gp(){throw A.b(A.bV())}}
A.fU.prototype={
gA(a){return new A.jx(J.a0(this.a),this.$ti.h("jx<1>"))}}
A.jx.prototype={
l(){var s,r
for(s=this.a,r=this.$ti.c;s.l();)if(r.b(s.gp()))return!0
return!1},
gp(){return this.$ti.c.a(this.a.gp())}}
A.fy.prototype={
ghM(){var s,r,q
for(s=this.a,r=A.p(s),s=new A.cp(J.a0(s.a),s.b,r.h("cp<1,2>")),r=r.y[1];s.l();){q=s.a
if(q==null)q=r.a(q)
if(q!=null)return q}return null},
gE(a){return this.ghM()==null},
gaO(a){return this.ghM()!=null},
gA(a){var s=this.a
return new A.iM(new A.cp(J.a0(s.a),s.b,A.p(s).h("cp<1,2>")))}}
A.iM.prototype={
l(){var s,r,q
this.b=null
for(s=this.a,r=s.$ti.y[1];s.l();){q=s.a
if(q==null)q=r.a(q)
if(q!=null){this.b=q
return!0}}return!1},
gp(){var s=this.b
return s==null?A.r(A.bV()):s}}
A.fe.prototype={
sk(a,b){throw A.b(A.Q(u.O))},
q(a,b){throw A.b(A.Q("Cannot add to a fixed-length list"))}}
A.jn.prototype={
m(a,b,c){throw A.b(A.Q("Cannot modify an unmodifiable list"))},
sk(a,b){throw A.b(A.Q("Cannot change the length of an unmodifiable list"))},
q(a,b){throw A.b(A.Q("Cannot add to an unmodifiable list"))},
cL(a,b){throw A.b(A.Q("Cannot modify an unmodifiable list"))},
R(a,b,c,d,e){throw A.b(A.Q("Cannot modify an unmodifiable list"))},
aj(a,b,c,d){return this.R(0,b,c,d,0)}}
A.eb.prototype={}
A.d7.prototype={
gk(a){return J.aL(this.a)},
X(a,b){var s=this.a,r=J.aa(s)
return r.X(s,r.gk(s)-1-b)}}
A.fJ.prototype={
gv(a){var s=this._hashCode
if(s!=null)return s
s=664597*B.a.gv(this.a)&536870911
this._hashCode=s
return s},
j(a){return'Symbol("'+A.AQ(this)+'")'},
D(a,b){if(b==null)return!1
return b instanceof A.fJ&&this.a===b.a}}
A.hC.prototype={}
A.hk.prototype={$r:"+immediateRestart(1)",$s:1}
A.N.prototype={$r:"+(1,2)",$s:2}
A.hl.prototype={$r:"+basicSupport,supportsReadWriteUnsafe(1,2)",$s:3}
A.hm.prototype={$r:"+controller,sync(1,2)",$s:4}
A.k7.prototype={$r:"+downloaded,total(1,2)",$s:5}
A.eA.prototype={$r:"+file,outFlags(1,2)",$s:6}
A.k8.prototype={$r:"+name,parameters(1,2)",$s:7}
A.k9.prototype={$r:"+result,resultCode(1,2)",$s:8}
A.hn.prototype={$r:"+(1,2,3)",$s:9}
A.ka.prototype={$r:"+autocommit,lastInsertRowid,result(1,2,3)",$s:10}
A.kb.prototype={$r:"+connectName,connectPort,lockName(1,2,3)",$s:11}
A.kc.prototype={$r:"+hasSynced,lastSyncedAt,priority(1,2,3)",$s:12}
A.kd.prototype={$r:"+atLast,priority,sinceLast,targetCount(1,2,3,4)",$s:13}
A.f1.prototype={
bl(a,b,c){var s=A.p(this)
return A.wy(this,s.c,s.y[1],b,c)},
gE(a){return this.gk(this)===0},
j(a){return A.ny(this)},
gbm(){return new A.eE(this.nj(),A.p(this).h("eE<K<1,2>>"))},
nj(){var s=this
return function(){var r=0,q=1,p=[],o,n,m
return function $async$gbm(a,b,c){if(b===1){p.push(c)
r=q}for(;;)switch(r){case 0:o=s.ga3(),o=o.gA(o),n=A.p(s).h("K<1,2>")
case 2:if(!o.l()){r=3
break}m=o.gp()
r=4
return a.b=new A.K(m,s.i(0,m),n),1
case 4:r=2
break
case 3:return 0
case 1:return a.c=p.at(-1),3}}}},
cA(a,b,c,d){var s=A.S(c,d)
this.ad(0,new A.lQ(this,b,s))
return s},
$ia3:1}
A.lQ.prototype={
$2(a,b){var s=this.b.$2(a,b)
this.c.m(0,s.a,s.b)},
$S(){return A.p(this.a).h("~(1,2)")}}
A.bo.prototype={
gk(a){return this.b.length},
ghX(){var s=this.$keys
if(s==null){s=Object.keys(this.a)
this.$keys=s}return s},
F(a){if(typeof a!="string")return!1
if("__proto__"===a)return!1
return this.a.hasOwnProperty(a)},
i(a,b){if(!this.F(b))return null
return this.b[this.a[b]]},
ad(a,b){var s,r,q=this.ghX(),p=this.b
for(s=q.length,r=0;r<s;++r)b.$2(q[r],p[r])},
ga3(){return new A.hb(this.ghX(),this.$ti.h("hb<1>"))}}
A.hb.prototype={
gk(a){return this.a.length},
gE(a){return 0===this.a.length},
gaO(a){return 0!==this.a.length},
gA(a){var s=this.a
return new A.eu(s,s.length,this.$ti.h("eu<1>"))}}
A.eu.prototype={
gp(){var s=this.d
return s==null?this.$ti.c.a(s):s},
l(){var s=this,r=s.c
if(r>=s.b){s.d=null
return!1}s.d=s.a[r]
s.c=r+1
return!0}}
A.f2.prototype={
q(a,b){A.zH()}}
A.f3.prototype={
gk(a){return this.b},
gE(a){return this.b===0},
gaO(a){return this.b!==0},
gA(a){var s,r=this,q=r.$keys
if(q==null){q=Object.keys(r.a)
r.$keys=q}s=q
return new A.eu(s,s.length,r.$ti.h("eu<1>"))},
W(a,b){if("__proto__"===b)return!1
return this.a.hasOwnProperty(b)},
dt(a){return A.Ad(this,this.$ti.c)}}
A.nh.prototype={
D(a,b){if(b==null)return!1
return b instanceof A.fj&&this.a.D(0,b.a)&&A.vO(this)===A.vO(b)},
gv(a){return A.c_(this.a,A.vO(this),B.d,B.d,B.d,B.d)},
j(a){var s=B.c.bp([A.bj(this.$ti.c)],", ")
return this.a.j(0)+" with "+("<"+s+">")}}
A.fj.prototype={
$1(a){return this.a.$1$1(a,this.$ti.y[0])},
$2(a,b){return this.a.$1$2(a,b,this.$ti.y[0])},
$S(){return A.DN(A.kG(this.a),this.$ti)}}
A.fA.prototype={}
A.pg.prototype={
ba(a){var s,r,q=this,p=new RegExp(q.a).exec(a)
if(p==null)return null
s=Object.create(null)
r=q.b
if(r!==-1)s.arguments=p[r+1]
r=q.c
if(r!==-1)s.argumentsExpr=p[r+1]
r=q.d
if(r!==-1)s.expr=p[r+1]
r=q.e
if(r!==-1)s.method=p[r+1]
r=q.f
if(r!==-1)s.receiver=p[r+1]
return s}}
A.fz.prototype={
j(a){return"Null check operator used on a null value"}}
A.iv.prototype={
j(a){var s,r=this,q="NoSuchMethodError: method not found: '",p=r.b
if(p==null)return"NoSuchMethodError: "+r.a
s=r.c
if(s==null)return q+p+"' ("+r.a+")"
return q+p+"' on '"+s+"' ("+r.a+")"}}
A.jm.prototype={
j(a){var s=this.a
return s.length===0?"Error":"Error: "+s}}
A.iO.prototype={
j(a){return"Throw of null ('"+(this.a===null?"null":"undefined")+"' from JavaScript)"},
$iJ:1}
A.fa.prototype={}
A.hq.prototype={
j(a){var s,r=this.b
if(r!=null)return r
r=this.a
s=r!==null&&typeof r==="object"?r.stack:null
return this.b=s==null?"":s},
$iaj:1}
A.cR.prototype={
j(a){var s=this.constructor,r=s==null?null:s.name
return"Closure '"+A.yD(r==null?"unknown":r)+"'"},
ga4(a){var s=A.kG(this)
return A.bj(s==null?A.ba(this):s)},
gpt(){return this},
$C:"$1",
$R:1,
$D:null}
A.lB.prototype={$C:"$0",$R:0}
A.lC.prototype={$C:"$2",$R:2}
A.p5.prototype={}
A.oo.prototype={
j(a){var s=this.$static_name
if(s==null)return"Closure of unknown static method"
return"Closure '"+A.yD(s)+"'"}}
A.eW.prototype={
D(a,b){if(b==null)return!1
if(this===b)return!0
if(!(b instanceof A.eW))return!1
return this.$_target===b.$_target&&this.a===b.a},
gv(a){return(A.kI(this.a)^A.e_(this.$_target))>>>0},
j(a){return"Closure '"+this.$_name+"' of "+("Instance of '"+A.iU(this.a)+"'")}}
A.j0.prototype={
j(a){return"RuntimeError: "+this.a}}
A.aZ.prototype={
gk(a){return this.a},
gE(a){return this.a===0},
ga3(){return new A.b_(this,A.p(this).h("b_<1>"))},
gbm(){return new A.aF(this,A.p(this).h("aF<1,2>"))},
F(a){var s,r
if(typeof a=="string"){s=this.b
if(s==null)return!1
return s[a]!=null}else if(typeof a=="number"&&(a&0x3fffffff)===a){r=this.c
if(r==null)return!1
return r[a]!=null}else return this.j7(a)},
j7(a){var s=this.d
if(s==null)return!1
return this.cw(this.hR(s,a),a)>=0},
a7(a,b){b.ad(0,new A.np(this))},
i(a,b){var s,r,q,p,o=null
if(typeof b=="string"){s=this.b
if(s==null)return o
r=s[b]
q=r==null?o:r.b
return q}else if(typeof b=="number"&&(b&0x3fffffff)===b){p=this.c
if(p==null)return o
r=p[b]
q=r==null?o:r.b
return q}else return this.j8(b)},
j8(a){var s,r,q=this.d
if(q==null)return null
s=this.hR(q,a)
r=this.cw(s,a)
if(r<0)return null
return s[r].b},
m(a,b,c){var s,r,q=this
if(typeof b=="string"){s=q.b
q.hp(s==null?q.b=q.fh():s,b,c)}else if(typeof b=="number"&&(b&0x3fffffff)===b){r=q.c
q.hp(r==null?q.c=q.fh():r,b,c)}else q.ja(b,c)},
ja(a,b){var s,r,q,p=this,o=p.d
if(o==null)o=p.d=p.fh()
s=p.dg(a)
r=o[s]
if(r==null)o[s]=[p.fi(a,b)]
else{q=p.cw(r,a)
if(q>=0)r[q].b=b
else r.push(p.fi(a,b))}},
cC(a,b){var s,r,q=this
if(q.F(a)){s=q.i(0,a)
return s==null?A.p(q).y[1].a(s):s}r=b.$0()
q.m(0,a,r)
return r},
H(a,b){var s=this
if(typeof b=="string")return s.i9(s.b,b)
else if(typeof b=="number"&&(b&0x3fffffff)===b)return s.i9(s.c,b)
else return s.j9(b)},
j9(a){var s,r,q,p,o=this,n=o.d
if(n==null)return null
s=o.dg(a)
r=n[s]
q=o.cw(r,a)
if(q<0)return null
p=r.splice(q,1)[0]
o.ir(p)
if(r.length===0)delete n[s]
return p.b},
aF(a){var s=this
if(s.a>0){s.b=s.c=s.d=s.e=s.f=null
s.a=0
s.fg()}},
ad(a,b){var s=this,r=s.e,q=s.r
while(r!=null){b.$2(r.a,r.b)
if(q!==s.r)throw A.b(A.am(s))
r=r.c}},
hp(a,b,c){var s=a[b]
if(s==null)a[b]=this.fi(b,c)
else s.b=c},
i9(a,b){var s
if(a==null)return null
s=a[b]
if(s==null)return null
this.ir(s)
delete a[b]
return s.b},
fg(){this.r=this.r+1&1073741823},
fi(a,b){var s,r=this,q=new A.ns(a,b)
if(r.e==null)r.e=r.f=q
else{s=r.f
s.toString
q.d=s
r.f=s.c=q}++r.a
r.fg()
return q},
ir(a){var s=this,r=a.d,q=a.c
if(r==null)s.e=q
else r.c=q
if(q==null)s.f=r
else q.d=r;--s.a
s.fg()},
dg(a){return J.U(a)&1073741823},
hR(a,b){return a[this.dg(b)]},
cw(a,b){var s,r
if(a==null)return-1
s=a.length
for(r=0;r<s;++r)if(J.z(a[r].a,b))return r
return-1},
j(a){return A.ny(this)},
fh(){var s=Object.create(null)
s["<non-identifier-key>"]=s
delete s["<non-identifier-key>"]
return s}}
A.np.prototype={
$2(a,b){this.a.m(0,a,b)},
$S(){return A.p(this.a).h("~(1,2)")}}
A.ns.prototype={}
A.b_.prototype={
gk(a){return this.a.a},
gE(a){return this.a.a===0},
gA(a){var s=this.a
return new A.d_(s,s.r,s.e)},
W(a,b){return this.a.F(b)}}
A.d_.prototype={
gp(){return this.d},
l(){var s,r=this,q=r.a
if(r.b!==q.r)throw A.b(A.am(q))
s=r.c
if(s==null){r.d=null
return!1}else{r.d=s.a
r.c=s.c
return!0}}}
A.bW.prototype={
gk(a){return this.a.a},
gE(a){return this.a.a===0},
gA(a){var s=this.a
return new A.b0(s,s.r,s.e)}}
A.b0.prototype={
gp(){return this.d},
l(){var s,r=this,q=r.a
if(r.b!==q.r)throw A.b(A.am(q))
s=r.c
if(s==null){r.d=null
return!1}else{r.d=s.b
r.c=s.c
return!0}}}
A.aF.prototype={
gk(a){return this.a.a},
gE(a){return this.a.a===0},
gA(a){var s=this.a
return new A.iC(s,s.r,s.e,this.$ti.h("iC<1,2>"))}}
A.iC.prototype={
gp(){var s=this.d
s.toString
return s},
l(){var s,r=this,q=r.a
if(r.b!==q.r)throw A.b(A.am(q))
s=r.c
if(s==null){r.d=null
return!1}else{r.d=new A.K(s.a,s.b,r.$ti.h("K<1,2>"))
r.c=s.c
return!0}}}
A.fm.prototype={
dg(a){return A.kI(a)&1073741823},
cw(a,b){var s,r,q
if(a==null)return-1
s=a.length
for(r=0;r<s;++r){q=a[r].a
if(q==null?b==null:q===b)return r}return-1}}
A.ug.prototype={
$1(a){return this.a(a)},
$S:48}
A.uh.prototype={
$2(a,b){return this.a(a,b)},
$S:63}
A.ui.prototype={
$1(a){return this.a(a)},
$S:142}
A.hj.prototype={
ga4(a){return A.bj(this.hS())},
hS(){return A.DA(this.$r,this.cR())},
j(a){return this.iq(!1)},
iq(a){var s,r,q,p,o,n=this.le(),m=this.cR(),l=(a?"Record ":"")+"("
for(s=n.length,r="",q=0;q<s;++q,r=", "){l+=r
p=n[q]
if(typeof p=="string")l=l+p+": "
o=m[q]
l=a?l+A.wK(o):l+A.q(o)}l+=")"
return l.charCodeAt(0)==0?l:l},
le(){var s,r=this.$s
while($.rV.length<=r)$.rV.push(null)
s=$.rV[r]
if(s==null){s=this.l0()
$.rV[r]=s}return s},
l0(){var s,r,q,p=this.$r,o=p.indexOf("("),n=p.substring(1,o),m=p.substring(o),l=m==="()"?0:m.replace(/[^,]/g,"").length+1,k=A.u(new Array(l),t.hf)
for(s=0;s<l;++s)k[s]=s
if(n!==""){r=n.split(",")
s=r.length
for(q=l;s>0;){--q;--s
k[q]=r[s]}}return A.nv(k,t.K)}}
A.k4.prototype={
cR(){return[this.a,this.b]},
D(a,b){if(b==null)return!1
return b instanceof A.k4&&this.$s===b.$s&&J.z(this.a,b.a)&&J.z(this.b,b.b)},
gv(a){return A.c_(this.$s,this.a,this.b,B.d,B.d,B.d)}}
A.k3.prototype={
cR(){return[this.a]},
D(a,b){if(b==null)return!1
return b instanceof A.k3&&this.$s===b.$s&&J.z(this.a,b.a)},
gv(a){return A.c_(this.$s,this.a,B.d,B.d,B.d,B.d)}}
A.k5.prototype={
cR(){return[this.a,this.b,this.c]},
D(a,b){var s=this
if(b==null)return!1
return b instanceof A.k5&&s.$s===b.$s&&J.z(s.a,b.a)&&J.z(s.b,b.b)&&J.z(s.c,b.c)},
gv(a){var s=this
return A.c_(s.$s,s.a,s.b,s.c,B.d,B.d)}}
A.k6.prototype={
cR(){return this.a},
D(a,b){if(b==null)return!1
return b instanceof A.k6&&this.$s===b.$s&&A.BO(this.a,b.a)},
gv(a){return A.c_(this.$s,A.Ao(this.a),B.d,B.d,B.d,B.d)}}
A.fl.prototype={
j(a){return"RegExp/"+this.a+"/"+this.b.flags},
glA(){var s=this,r=s.c
if(r!=null)return r
r=s.b
return s.c=A.uZ(s.a,r.multiline,!r.ignoreCase,r.unicode,r.dotAll,"g")},
glz(){var s=this,r=s.d
if(r!=null)return r
r=s.b
return s.d=A.uZ(s.a,r.multiline,!r.ignoreCase,r.unicode,r.dotAll,"y")},
iY(a){var s=this.b.exec(a)
if(s==null)return null
return new A.ey(s)},
fv(a,b,c){var s=b.length
if(c>s)throw A.b(A.ab(c,0,s,null,null))
return new A.jB(this,b,c)},
e1(a,b){return this.fv(0,b,0)},
ld(a,b){var s,r=this.glA()
r.lastIndex=b
s=r.exec(a)
if(s==null)return null
return new A.ey(s)},
lc(a,b){var s,r=this.glz()
r.lastIndex=b
s=r.exec(a)
if(s==null)return null
return new A.ey(s)},
cB(a,b,c){if(c<0||c>b.length)throw A.b(A.ab(c,0,b.length,null,null))
return this.lc(b,c)}}
A.ey.prototype={
gC(){var s=this.b
return s.index+s[0].length},
i(a,b){return this.b[b]},
$id1:1,
$iiW:1}
A.jB.prototype={
gA(a){return new A.jC(this.a,this.b,this.c)}}
A.jC.prototype={
gp(){var s=this.d
return s==null?t.lu.a(s):s},
l(){var s,r,q,p,o,n,m=this,l=m.b
if(l==null)return!1
s=m.c
r=l.length
if(s<=r){q=m.a
p=q.ld(l,s)
if(p!=null){m.d=p
o=p.gC()
if(p.b.index===o){s=!1
if(q.b.unicode){q=m.c
n=q+1
if(n<r){r=l.charCodeAt(q)
if(r>=55296&&r<=56319){s=l.charCodeAt(n)
s=s>=56320&&s<=57343}}}o=(s?o+1:o)+1}m.c=o
return!0}}m.b=m.d=null
return!1}}
A.fI.prototype={
gC(){return this.a+this.c.length},
i(a,b){if(b!==0)throw A.b(A.nW(b,null))
return this.c},
$id1:1}
A.kn.prototype={
gA(a){return new A.t9(this.a,this.b,this.c)}}
A.t9.prototype={
l(){var s,r,q=this,p=q.c,o=q.b,n=o.length,m=q.a,l=m.length
if(p+n>l){q.d=null
return!1}s=m.indexOf(o,p)
if(s<0){q.c=l+1
q.d=null
return!1}r=s+n
q.d=new A.fI(s,o)
q.c=r===q.c?r+1:r
return!0},
gp(){var s=this.d
s.toString
return s}}
A.jL.prototype={
dP(){var s=this.b
if(s===this)throw A.b(new A.cZ("Local '"+this.a+"' has not been initialized."))
return s},
aV(){var s=this.b
if(s===this)throw A.b(A.wu(this.a))
return s}}
A.dW.prototype={
gjb(a){return a.byteLength},
ga4(a){return B.bF},
e2(a,b,c){A.kA(a,b,c)
return c==null?new Uint8Array(a,b):new Uint8Array(a,b,c)},
iC(a){return this.e2(a,0,null)},
$ia_:1,
$icM:1}
A.bD.prototype={$ibD:1}
A.fv.prototype={
gau(a){if(((a.$flags|0)&2)!==0)return new A.ku(a.buffer)
else return a.buffer},
lr(a,b,c,d){var s=A.ab(b,0,c,d,null)
throw A.b(s)},
hu(a,b,c,d){if(b>>>0!==b||b>c)this.lr(a,b,c,d)}}
A.ku.prototype={
gjb(a){return this.a.byteLength},
e2(a,b,c){var s=A.b3(this.a,b,c)
s.$flags=3
return s},
iC(a){return this.e2(0,0,null)},
$icM:1}
A.fu.prototype={
ga4(a){return B.bG},
$ia_:1,
$iuO:1}
A.dX.prototype={
gk(a){return a.length},
ih(a,b,c,d,e){var s,r,q=a.length
this.hu(a,b,q,"start")
this.hu(a,c,q,"end")
if(b>c)throw A.b(A.ab(b,0,c,null,null))
s=c-b
if(e<0)throw A.b(A.H(e,null))
r=d.length
if(r-e<s)throw A.b(A.C("Not enough elements"))
if(e!==0||r!==s)d=d.subarray(e,e+s)
a.set(d,b)},
$iaE:1,
$iaY:1}
A.cq.prototype={
i(a,b){A.cf(b,a,a.length)
return a[b]},
m(a,b,c){a.$flags&2&&A.A(a)
A.cf(b,a,a.length)
a[b]=c},
R(a,b,c,d,e){a.$flags&2&&A.A(a,5)
if(t.dQ.b(d)){this.ih(a,b,c,d,e)
return}this.hk(a,b,c,d,e)},
aj(a,b,c,d){return this.R(a,b,c,d,0)},
$ix:1,
$im:1,
$it:1}
A.b2.prototype={
m(a,b,c){a.$flags&2&&A.A(a)
A.cf(b,a,a.length)
a[b]=c},
R(a,b,c,d,e){a.$flags&2&&A.A(a,5)
if(t.aj.b(d)){this.ih(a,b,c,d,e)
return}this.hk(a,b,c,d,e)},
aj(a,b,c,d){return this.R(a,b,c,d,0)},
$ix:1,
$im:1,
$it:1}
A.iF.prototype={
ga4(a){return B.bH},
$ia_:1,
$imE:1}
A.iG.prototype={
ga4(a){return B.bI},
$ia_:1,
$imF:1}
A.iH.prototype={
ga4(a){return B.bJ},
i(a,b){A.cf(b,a,a.length)
return a[b]},
$ia_:1,
$ini:1}
A.iI.prototype={
ga4(a){return B.bK},
i(a,b){A.cf(b,a,a.length)
return a[b]},
$ia_:1,
$inj:1}
A.iJ.prototype={
ga4(a){return B.bL},
i(a,b){A.cf(b,a,a.length)
return a[b]},
$ia_:1,
$ink:1}
A.iK.prototype={
ga4(a){return B.bO},
i(a,b){A.cf(b,a,a.length)
return a[b]},
$ia_:1,
$ipi:1}
A.fw.prototype={
ga4(a){return B.bP},
i(a,b){A.cf(b,a,a.length)
return a[b]},
bR(a,b,c){return new Uint32Array(a.subarray(b,A.xR(b,c,a.length)))},
$ia_:1,
$ipj:1}
A.fx.prototype={
ga4(a){return B.bQ},
gk(a){return a.length},
i(a,b){A.cf(b,a,a.length)
return a[b]},
$ia_:1,
$ipk:1}
A.d2.prototype={
ga4(a){return B.bR},
gk(a){return a.length},
i(a,b){A.cf(b,a,a.length)
return a[b]},
bR(a,b,c){return new Uint8Array(a.subarray(b,A.xR(b,c,a.length)))},
$ia_:1,
$id2:1,
$ibe:1}
A.he.prototype={}
A.hf.prototype={}
A.hg.prototype={}
A.hh.prototype={}
A.bq.prototype={
h(a){return A.hx(v.typeUniverse,this,a)},
I(a){return A.xx(v.typeUniverse,this,a)}}
A.jT.prototype={}
A.tg.prototype={
j(a){return A.b8(this.a,null)}}
A.jP.prototype={
j(a){return this.a}}
A.ht.prototype={$ic3:1}
A.qp.prototype={
$1(a){var s=this.a,r=s.a
s.a=null
r.$0()},
$S:10}
A.qo.prototype={
$1(a){var s,r
this.a.a=a
s=this.b
r=this.c
s.firstChild?s.removeChild(r):s.appendChild(r)},
$S:133}
A.qq.prototype={
$0(){this.a.$0()},
$S:1}
A.qr.prototype={
$0(){this.a.$0()},
$S:1}
A.te.prototype={
kM(a,b){if(self.setTimeout!=null)this.b=self.setTimeout(A.dz(new A.tf(this,b),0),a)
else throw A.b(A.Q("`setTimeout()` not found."))},
u(){if(self.setTimeout!=null){var s=this.b
if(s==null)return
self.clearTimeout(s)
this.b=null}else throw A.b(A.Q("Canceling a timer."))}}
A.tf.prototype={
$0(){this.a.b=null
this.b.$0()},
$S:0}
A.fX.prototype={
V(a){var s,r=this
if(a==null)a=r.$ti.c.a(a)
if(!r.b)r.a.aD(a)
else{s=r.a
if(r.$ti.h("n<1>").b(a))s.ht(a)
else s.bU(a)}},
L(){return this.V(null)},
b7(a,b){var s
if(b==null)b=A.ch(a)
s=this.a
if(this.b)s.ab(new A.a2(a,b))
else s.T(new A.a2(a,b))},
ac(a){return this.b7(a,null)},
$icU:1}
A.ty.prototype={
$1(a){return this.a.$2(0,a)},
$S:13}
A.tz.prototype={
$2(a,b){this.a.$2(1,new A.fa(a,b))},
$S:88}
A.u1.prototype={
$2(a,b){this.a(a,b)},
$S:105}
A.tw.prototype={
$0(){var s=this.a,r=s.a,q=r.b
if((q&1)!==0?(r.ga6().e&4)!==0:(q&2)===0){s.b=!0
return}s=s.c!=null?2:0
this.b.$2(s,null)},
$S:0}
A.tx.prototype={
$1(a){var s=this.a.c!=null?2:0
this.b.$2(s,null)},
$S:10}
A.jE.prototype={
kH(a,b){this.a.d=new A.qw(this,a)}}
A.qw.prototype={
$0(){var s=$.o,r=this.b,q=new A.qx(s,r),p=this.a,o=p.a
o.f=new A.qu(p,q)
o.r=new A.qv(p,s,r)
q.$0()},
$S:0}
A.qx.prototype={
$0(){var s=this.a
s.bD(s,new A.qt(this.b))},
$S:1}
A.qt.prototype={
$0(){this.a.$2(0,null)},
$S:0}
A.qu.prototype={
$0(){var s=this.a
if(s.b){s.b=!1
this.b.$0()}},
$S:0}
A.qv.prototype={
$0(){var s,r=this.a
if((r.a.b&4)===0){r.c=new A.l($.o,t._)
if(r.b){r.b=!1
s=this.b
s.bD(s,new A.qs(this.c))}return r.c}},
$S:108}
A.qs.prototype={
$0(){this.a.$2(2,null)},
$S:0}
A.ha.prototype={
j(a){return"IterationMarker("+this.b+", "+A.q(this.a)+")"}}
A.kp.prototype={
gp(){return this.b},
m4(a,b){var s,r,q
a=a
b=b
s=this.a
for(;;)try{r=s(this,a,b)
return r}catch(q){b=q
a=1}},
l(){var s,r,q,p,o=this,n=null,m=0
for(;;){s=o.d
if(s!=null)try{if(s.l()){o.b=s.gp()
return!0}else o.d=null}catch(r){n=r
m=1
o.d=null}q=o.m4(m,n)
if(1===q)return!0
if(0===q){o.b=null
p=o.e
if(p==null||p.length===0){o.a=A.xr
return!1}o.a=p.pop()
m=0
n=null
continue}if(2===q){m=0
n=null
continue}if(3===q){n=o.c
o.c=null
p=o.e
if(p==null||p.length===0){o.b=null
o.a=A.xr
throw n
return!1}o.a=p.pop()
m=1
continue}throw A.b(A.C("sync*"))}return!1},
pv(a){var s,r,q=this
if(a instanceof A.eE){s=a.a()
r=q.e
if(r==null)r=q.e=[]
r.push(q.a)
q.a=s
return 2}else{q.d=J.a0(a)
return 2}}}
A.eE.prototype={
gA(a){return new A.kp(this.a())}}
A.a2.prototype={
j(a){return A.q(this.a)},
$iV:1,
gbz(){return this.b}}
A.ao.prototype={
gaw(){return!0}}
A.dj.prototype={
b1(){},
b2(){}}
A.c9.prototype={
sjf(a){throw A.b(A.Q(u.t))},
sjg(a){throw A.b(A.Q(u.t))},
gbA(){return new A.ao(this,A.p(this).h("ao<1>"))},
gal(){return this.c<4},
dK(){var s=this.r
return s==null?this.r=new A.l($.o,t.D):s},
ia(a){var s=a.CW,r=a.ch
if(s==null)this.d=r
else s.ch=r
if(r==null)this.e=s
else r.CW=s
a.CW=a
a.ch=a},
fn(a,b,c,d){var s,r,q,p,o,n,m,l,k,j=this
if((j.c&4)!==0)return A.xg(c,A.p(j).c)
s=A.p(j)
r=$.o
q=d?1:0
p=b!=null?32:0
o=A.jH(r,a,s.c)
n=A.jI(r,b)
m=c==null?A.u2():c
l=new A.dj(j,o,n,r.b3(r,m,t.H),r,q|p,s.h("dj<1>"))
l.CW=l
l.ch=l
l.ay=j.c&1
k=j.e
j.e=l
l.ch=null
l.CW=k
if(k==null)j.d=l
else k.ch=l
if(j.d===l)A.kD(j.a)
return l},
i6(a){var s,r=this
A.p(r).h("dj<1>").a(a)
if(a.ch===a)return null
s=a.ay
if((s&2)!==0)a.ay=s|4
else{r.ia(a)
if((r.c&2)===0&&r.d==null)r.eP()}return null},
i7(a){},
i8(a){},
ak(){if((this.c&4)!==0)return new A.aU("Cannot add new events after calling close")
return new A.aU("Cannot add new events while doing an addStream")},
q(a,b){if(!this.gal())throw A.b(this.ak())
this.a1(b)},
af(a,b){var s
if(!this.gal())throw A.b(this.ak())
s=A.aw(a,b)
this.bj(s.a,s.b)},
n(){var s,r,q=this
if((q.c&4)!==0){s=q.r
s.toString
return s}if(!q.gal())throw A.b(q.ak())
q.c|=4
r=q.dK()
q.bE()
return r},
e0(a,b){var s,r=this
if(!r.gal())throw A.b(r.ak())
r.c|=8
s=A.B7(r,a,!1)
r.f=s
return s.a},
iA(a){return this.e0(a,null)},
N(a){this.a1(a)},
aa(a,b){this.bj(a,b)},
Z(){var s=this.f
s.toString
this.f=null
this.c&=4294967287
s.a.aD(null)},
f4(a){var s,r,q,p=this,o=p.c
if((o&2)!==0)throw A.b(A.C(u.c))
s=p.d
if(s==null)return
r=o&1
p.c=o^3
while(s!=null){o=s.ay
if((o&1)===r){s.ay=o|2
a.$1(s)
o=s.ay^=1
q=s.ch
if((o&4)!==0)p.ia(s)
s.ay&=4294967293
s=q}else s=s.ch}p.c&=4294967293
if(p.d==null)p.eP()},
eP(){if((this.c&4)!==0){var s=this.r
if((s.a&30)===0)s.aD(null)}A.kD(this.b)},
$iah:1,
$ibF:1,
sje(a){return this.a=a},
sjd(a){return this.b=a}}
A.dt.prototype={
gal(){return A.c9.prototype.gal.call(this)&&(this.c&2)===0},
ak(){if((this.c&2)!==0)return new A.aU(u.c)
return this.ks()},
a1(a){var s=this,r=s.d
if(r==null)return
if(r===s.e){s.c|=2
r.N(a)
s.c&=4294967293
if(s.d==null)s.eP()
return}s.f4(new A.tb(s,a))},
bj(a,b){if(this.d==null)return
this.f4(new A.td(this,a,b))},
bE(){var s=this
if(s.d!=null)s.f4(new A.tc(s))
else s.r.aD(null)}}
A.tb.prototype={
$1(a){a.N(this.b)},
$S(){return this.a.$ti.h("~(av<1>)")}}
A.td.prototype={
$1(a){a.aa(this.b,this.c)},
$S(){return this.a.$ti.h("~(av<1>)")}}
A.tc.prototype={
$1(a){a.Z()},
$S(){return this.a.$ti.h("~(av<1>)")}}
A.fY.prototype={
a1(a){var s
for(s=this.d;s!=null;s=s.ch)s.bd(new A.bu(a))},
bj(a,b){var s
for(s=this.d;s!=null;s=s.ch)s.bd(new A.eo(a,b))},
bE(){var s=this.d
if(s!=null)for(;s!=null;s=s.ch)s.bd(B.y)
else this.r.aD(null)}}
A.mN.prototype={
$0(){var s,r,q,p,o,n,m=null
try{m=this.a.$0()}catch(q){s=A.E(q)
r=A.M(q)
p=s
o=r
n=A.dw(p,o)
if(n==null)p=new A.a2(p,o)
else p=n
this.b.ab(p)
return}this.b.be(m)},
$S:0}
A.mQ.prototype={
$2(a,b){var s=this,r=s.a,q=--r.b
if(r.a!=null){r.a=null
r.d=a
r.c=b
if(q===0||s.c)s.d.ab(new A.a2(a,b))}else if(q===0&&!s.c){q=r.d
q.toString
r=r.c
r.toString
s.d.ab(new A.a2(q,r))}},
$S:5}
A.mP.prototype={
$1(a){var s,r,q,p,o,n,m=this,l=m.a,k=--l.b,j=l.a
if(j!=null){J.kP(j,m.b,a)
if(J.z(k,0)){l=m.d
s=A.u([],l.h("w<0>"))
for(q=j,p=q.length,o=0;o<q.length;q.length===p||(0,A.a6)(q),++o){r=q[o]
n=r
if(n==null)n=l.a(n)
J.hK(s,n)}m.c.bU(s)}}else if(J.z(k,0)&&!m.f){s=l.d
s.toString
l=l.c
l.toString
m.c.ab(new A.a2(s,l))}},
$S(){return this.d.h("D(0)")}}
A.mG.prototype={
$2(a,b){if(!this.a.b(a))throw A.b(a)
return this.c.$2(a,b)},
$S(){return this.d.h("0/(k,aj)")}}
A.jj.prototype={
j(a){var s=this.b.j(0)
return"TimeoutException after "+s+": "+this.a},
$iJ:1}
A.mH.prototype={
$1(a){var s,r,q,p,o,n,m=this
if(a===0){s=A.u([],m.c.h("w<0>"))
for(r=m.b,q=r.length,p=0;p<r.length;r.length===q||(0,A.a6)(r),++p){o=r[p]
n=o.b
if(n==null)o.$ti.c.a(n)
s.push(n)}m.a.V(s)}else{s=A.u([],t.b9)
for(r=m.b,q=r.length,p=0;p<r.length;r.length===q||(0,A.a6)(r),++p)s.push(r[p].c)
q=A.u([],m.c.h("w<0?>"))
for(n=r.length,p=0;p<r.length;r.length===n||(0,A.a6)(r),++p)q.push(r[p].b)
m.a.ac(new A.dY(B.c.iZ(s,A.Dk()),a))}},
$S:6}
A.mL.prototype={
$1(a){var s=this,r=s.a,q=s.b
if(a===0)r.V(new A.N(q.gjv(),s.c.gjv()))
else{q=q.c
r.ac(new A.dY(q==null?s.c.c:q,a))}},
$S:6}
A.dY.prototype={
j(a){var s,r,q="ParallelWaitError",p=this.c
if(p==null){p=this.d
s=p<=1
if(s)return q
return"ParallelWaitError("+p+" errors)"}s=this.d
r=s>1
if(r)s="("+s+" errors)"
else s=""
return q+s+": "+A.q(p.a)},
gbz(){var s=this.c
s=s==null?null:s.b
return s==null?A.V.prototype.gbz.call(this):s}}
A.bL.prototype={
gjv(){var s=this.b
if(s==null)this.$ti.c.a(s)
return s},
mm(a){this.a.bb(new A.rg(this,a),new A.rh(this,a),t.P)}}
A.rg.prototype={
$1(a){this.a.b=a
this.b.$1(0)},
$S(){return this.a.$ti.h("D(1)")}}
A.rh.prototype={
$2(a,b){this.a.c=new A.a2(a,b)
this.b.$1(1)},
$S:7}
A.rf.prototype={
$1(a){var s=this.a,r=s.a+=a
if(++s.b===this.b.length)this.c.$1(r)},
$S:6}
A.dk.prototype={
b7(a,b){if((this.a.a&30)!==0)throw A.b(A.C("Future already completed"))
this.ab(A.aw(a,b))},
ac(a){return this.b7(a,null)},
$icU:1}
A.a9.prototype={
V(a){var s=this.a
if((s.a&30)!==0)throw A.b(A.C("Future already completed"))
s.aD(a)},
L(){return this.V(null)},
ab(a){this.a.T(a)}}
A.L.prototype={
V(a){var s=this.a
if((s.a&30)!==0)throw A.b(A.C("Future already completed"))
s.be(a)},
L(){return this.V(null)},
ab(a){this.a.ab(a)}}
A.bg.prototype={
ob(a){var s
if((this.c&15)!==6)return!0
s=this.b.b
return s.dR(s,this.d,a.a,t.y,t.K)},
nE(a){var s,r=this.e,q=null,p=t.z,o=t.K,n=a.a,m=this.b.b
if(t.ng.b(r))q=m.ie(m,r,n,a.b,p,o,t.l)
else q=m.dR(m,r,n,p,o)
try{p=q
return p}catch(s){if(t.do.b(A.E(s))){if((this.c&1)!==0)throw A.b(A.H("The error handler of Future.then must return a value of the returned future's type","onError"))
throw A.b(A.H("The error handler of Future.catchError must return a value of the future's type","onError"))}else throw s}}}
A.l.prototype={
bb(a,b,c){var s,r,q=$.o
if(q===B.f){if(b!=null&&!t.ng.b(b)&&!t.mq.b(b))throw A.b(A.aW(b,"onError",u.w))}else{a=q.c0(q,a,c.h("0/"),this.$ti.c)
if(b!=null)b=A.y3(b,q)}s=new A.l($.o,c.h("l<0>"))
r=b==null?1:3
this.ck(new A.bg(s,r,a,b,this.$ti.h("@<1>").I(c).h("bg<1,2>")))
return s},
aK(a,b){return this.bb(a,null,b)},
io(a,b,c){var s=new A.l($.o,c.h("l<0>"))
this.ck(new A.bg(s,19,a,b,this.$ti.h("@<1>").I(c).h("bg<1,2>")))
return s},
lo(){var s,r
if(((this.a|=1)&4)!==0){s=this
do s=s.c
while(r=s.a,(r&4)!==0)
s.a=r|1}},
iK(a){var s=this.$ti,r=$.o,q=new A.l(r,s)
if(r!==B.f)a=A.y3(a,r)
this.ck(new A.bg(q,2,null,a,s.h("bg<1,1>")))
return q},
J(a){var s=this.$ti,r=$.o,q=new A.l(r,s)
if(r!==B.f)a=r.b3(r,a,t.z)
this.ck(new A.bg(q,8,a,null,s.h("bg<1,1>")))
return q},
m9(a){this.a=this.a&1|16
this.c=a},
dH(a){this.a=a.a&30|this.a&1
this.c=a.c},
ck(a){var s=this,r=s.a
if(r<=3){a.a=s.c
s.c=a}else{if((r&4)!==0){r=s.c
if((r.a&24)===0){r.ck(a)
return}s.dH(r)}r=s.b
r.bD(r,new A.ri(s,a))}},
i4(a){var s,r,q,p,o,n=this,m={}
m.a=a
if(a==null)return
s=n.a
if(s<=3){r=n.c
n.c=a
if(r!=null){q=a.a
for(p=a;q!=null;p=q,q=o)o=q.a
p.a=r}}else{if((s&4)!==0){s=n.c
if((s.a&24)===0){s.i4(a)
return}n.dH(s)}m.a=n.dQ(a)
s=n.b
s.bD(s,new A.rn(m,n))}},
cW(){var s=this.c
this.c=null
return this.dQ(s)},
dQ(a){var s,r,q
for(s=a,r=null;s!=null;r=s,s=q){q=s.a
s.a=r}return r},
be(a){var s,r=this
if(r.$ti.h("n<1>").b(a))A.rl(a,r,!0)
else{s=r.cW()
r.a=8
r.c=a
A.dp(r,s)}},
bU(a){var s=this,r=s.cW()
s.a=8
s.c=a
A.dp(s,r)},
l_(a){var s,r=this
if((a.a&16)!==0&&r.b.ax!=a.b.ax)return
s=r.cW()
r.dH(a)
A.dp(r,s)},
ab(a){var s=this.cW()
this.m9(a)
A.dp(this,s)},
kZ(a,b){this.ab(new A.a2(a,b))},
aD(a){if(this.$ti.h("n<1>").b(a)){this.ht(a)
return}this.hr(a)},
hr(a){var s
this.a^=2
s=this.b
s.bD(s,new A.rk(this,a))},
ht(a){A.rl(a,this,!1)
return},
T(a){var s
this.a^=2
s=this.b
s.bD(s,new A.rj(this,a))},
oA(a,b){var s,r,q,p=this,o={}
if((p.a&24)!==0){o=new A.l($.o,p.$ti)
o.aD(p)
return o}s=p.$ti
r=$.o
q=new A.l(r,s)
o.a=null
if(b==null)o.a=A.jk(a,new A.rt(q,a))
else o.a=A.jk(a,new A.ru(p,q,r,r.b3(r,b,s.h("1/"))))
p.bb(new A.rv(o,p,q),new A.rw(o,q),t.P)
return q},
$in:1}
A.ri.prototype={
$0(){A.dp(this.a,this.b)},
$S:0}
A.rn.prototype={
$0(){A.dp(this.b,this.a.a)},
$S:0}
A.rm.prototype={
$0(){A.rl(this.a.a,this.b,!0)},
$S:0}
A.rk.prototype={
$0(){this.a.bU(this.b)},
$S:0}
A.rj.prototype={
$0(){this.a.ab(this.b)},
$S:0}
A.rq.prototype={
$0(){var s,r,q,p,o,n,m,l,k=this,j=null
try{q=k.a.a
p=q.b.b
j=p.c3(p,q.d,t.z)}catch(o){s=A.E(o)
r=A.M(o)
if(k.c&&k.b.a.c.a===s){q=k.a
q.c=k.b.a.c}else{q=s
p=r
if(p==null)p=A.ch(q)
n=k.a
n.c=new A.a2(q,p)
q=n}q.b=!0
return}if(j instanceof A.l&&(j.a&24)!==0){if((j.a&16)!==0){q=k.a
q.c=j.c
q.b=!0}return}if(j instanceof A.l){m=k.b.a
l=new A.l(m.b,m.$ti)
j.bb(new A.rr(l,m),new A.rs(l),t.H)
q=k.a
q.c=l
q.b=!1}},
$S:0}
A.rr.prototype={
$1(a){this.a.l_(this.b)},
$S:10}
A.rs.prototype={
$2(a,b){this.a.ab(new A.a2(a,b))},
$S:7}
A.rp.prototype={
$0(){var s,r,q,p,o,n,m
try{q=this.a
p=q.a
o=p.b.b
n=p.$ti
q.c=o.dR(o,p.d,this.b,n.h("2/"),n.c)}catch(m){s=A.E(m)
r=A.M(m)
q=s
p=r
if(p==null)p=A.ch(q)
o=this.a
o.c=new A.a2(q,p)
o.b=!0}},
$S:0}
A.ro.prototype={
$0(){var s,r,q,p,o,n,m,l=this
try{s=l.a.a.c
p=l.b
if(p.a.ob(s)&&p.a.e!=null){p.c=p.a.nE(s)
p.b=!1}}catch(o){r=A.E(o)
q=A.M(o)
p=l.a.a.c
if(p.a===r){n=l.b
n.c=p
p=n}else{p=r
n=q
if(n==null)n=A.ch(p)
m=l.b
m.c=new A.a2(p,n)
p=m}p.b=!0}},
$S:0}
A.rt.prototype={
$0(){var s=A.e7()
this.a.ab(new A.a2(new A.jj("Future not completed",this.b),s))},
$S:0}
A.ru.prototype={
$0(){var s,r,q,p,o,n=this
try{q=n.c
n.b.be(q.c3(q,n.d,n.a.$ti.h("1/")))}catch(p){s=A.E(p)
r=A.M(p)
q=s
o=r
if(o==null)o=A.ch(q)
n.b.ab(new A.a2(q,o))}},
$S:0}
A.rv.prototype={
$1(a){var s=this.a.a
if(s.b!=null){s.u()
this.c.bU(a)}},
$S(){return this.b.$ti.h("D(1)")}}
A.rw.prototype={
$2(a,b){var s=this.a.a
if(s.b!=null){s.u()
this.b.ab(new A.a2(a,b))}},
$S:7}
A.jD.prototype={}
A.B.prototype={
gaw(){return!1},
mE(a,b){var s,r=null,q={}
q.a=null
s=this.gaw()?q.a=new A.dt(r,r,b.h("dt<0>")):q.a=new A.cD(r,r,r,r,b.h("cD<0>"))
s.sje(new A.ov(q,this,a))
return q.a.gbA()},
nx(a,b,c,d){var s,r={},q=new A.l($.o,d.h("l<0>"))
r.a=b
s=this.B(null,!0,new A.oA(r,q),q.geY())
s.bt(new A.oB(r,this,c,s,q,d))
return q},
gk(a){var s={},r=new A.l($.o,t.hy)
s.a=0
this.B(new A.oC(s,this),!0,new A.oD(s,r),r.geY())
return r},
gah(a){var s=new A.l($.o,A.p(this).h("l<B.T>")),r=this.B(null,!0,new A.ow(s),s.geY())
r.bt(new A.ox(this,r,s))
return s}}
A.ov.prototype={
$0(){var s=this.b,r=this.a,q=r.a.gdG(),p=s.az(null,r.a.gaG(),q)
p.bt(new A.ou(r,s,this.c,p))
r.a.sjd(p.ge4())
if(!s.gaw()){s=r.a
s.sjf(p.gem())
s.sjg(p.gbN())}},
$S:0}
A.ou.prototype={
$1(a){var s,r,q,p,o,n,m,l=this,k=null
try{k=l.c.$1(a)}catch(p){s=A.E(p)
r=A.M(p)
o=s
n=r
m=A.dw(o,n)
if(m==null)m=new A.a2(o,n==null?A.ch(o):n)
q=m
l.a.a.af(q.a,q.b)
return}if(k!=null){o=l.d
o.ai()
l.a.a.iA(k).J(o.gbN())}},
$S(){return A.p(this.b).h("~(B.T)")}}
A.oA.prototype={
$0(){this.b.be(this.a.a)},
$S:0}
A.oB.prototype={
$1(a){var s=this,r=s.a,q=s.f
A.D3(new A.oy(r,s.c,a,q),new A.oz(r,q),A.Cl(s.d,s.e))},
$S(){return A.p(this.b).h("~(B.T)")}}
A.oy.prototype={
$0(){return this.b.$2(this.a.a,this.c)},
$S(){return this.d.h("0()")}}
A.oz.prototype={
$1(a){this.a.a=a},
$S(){return this.b.h("D(0)")}}
A.oC.prototype={
$1(a){++this.a.a},
$S(){return A.p(this.b).h("~(B.T)")}}
A.oD.prototype={
$0(){this.b.be(this.a.a)},
$S:0}
A.ow.prototype={
$0(){var s,r=A.e7(),q=new A.aU("No element")
A.iV(q,r)
s=A.dw(q,r)
if(s==null)s=new A.a2(q,r)
this.a.ab(s)},
$S:0}
A.ox.prototype={
$1(a){A.Cm(this.b,this.c,a)},
$S(){return A.p(this.a).h("~(B.T)")}}
A.fH.prototype={
gaw(){return this.a.gaw()},
B(a,b,c,d){return this.a.B(a,b,c,d)},
O(a){return this.B(a,null,null,null)},
az(a,b,c){return this.B(a,null,b,c)},
bq(a,b,c){return this.B(a,b,c,null)}}
A.je.prototype={}
A.cB.prototype={
gbA(){return new A.a4(this,A.p(this).h("a4<1>"))},
glM(){if((this.b&8)===0)return this.a
return this.a.c},
bW(){var s,r,q=this
if((q.b&8)===0){s=q.a
return s==null?q.a=new A.ez():s}r=q.a
s=r.c
return s==null?r.c=new A.ez():s},
ga6(){var s=this.a
return(this.b&8)!==0?s.c:s},
aq(){if((this.b&4)!==0)return new A.aU("Cannot add event after closing")
return new A.aU("Cannot add event while adding a stream")},
e0(a,b){var s,r,q,p=this,o=p.b
if(o>=4)throw A.b(p.aq())
if((o&2)!==0){o=new A.l($.o,t._)
o.aD(null)
return o}o=p.a
s=b===!0
r=new A.l($.o,t._)
q=s?A.B8(p):p.gdG()
q=a.B(p.geN(),s,p.geT(),q)
s=p.b
if((s&1)!==0?(p.ga6().e&4)!==0:(s&2)===0)q.ai()
p.a=new A.km(o,r,q)
p.b|=8
return r},
iA(a){return this.e0(a,null)},
dK(){var s=this.c
if(s==null)s=this.c=(this.b&2)!==0?$.cJ():new A.l($.o,t.D)
return s},
q(a,b){if(this.b>=4)throw A.b(this.aq())
this.N(b)},
af(a,b){var s
if(this.b>=4)throw A.b(this.aq())
s=A.aw(a,b)
this.aa(s.a,s.b)},
my(a){return this.af(a,null)},
n(){var s=this,r=s.b
if((r&4)!==0)return s.dK()
if(r>=4)throw A.b(s.aq())
s.hv()
return s.dK()},
hv(){var s=this.b|=4
if((s&1)!==0)this.bE()
else if((s&3)===0)this.bW().q(0,B.y)},
N(a){var s=this.b
if((s&1)!==0)this.a1(a)
else if((s&3)===0)this.bW().q(0,new A.bu(a))},
aa(a,b){var s=this.b
if((s&1)!==0)this.bj(a,b)
else if((s&3)===0)this.bW().q(0,new A.eo(a,b))},
Z(){var s=this.a
this.a=s.c
this.b&=4294967287
s.a.aD(null)},
fn(a,b,c,d){var s,r,q,p=this
if((p.b&3)!==0)throw A.b(A.C("Stream has already been listened to."))
s=A.Bq(p,a,b,c,d,A.p(p).c)
r=p.glM()
if(((p.b|=1)&8)!==0){q=p.a
q.c=s
q.b.am()}else p.a=s
s.ma(r)
s.f6(new A.t5(p))
return s},
i6(a){var s,r,q,p,o,n,m,l=this,k=null
if((l.b&8)!==0)k=l.a.u()
l.a=null
l.b=l.b&4294967286|2
s=l.r
if(s!=null)if(k==null)try{r=s.$0()
if(r instanceof A.l)k=r}catch(o){q=A.E(o)
p=A.M(o)
n=new A.l($.o,t.D)
n.T(new A.a2(q,p))
k=n}else k=k.J(s)
m=new A.t4(l)
if(k!=null)k=k.J(m)
else m.$0()
return k},
i7(a){if((this.b&8)!==0)this.a.b.ai()
A.kD(this.e)},
i8(a){if((this.b&8)!==0)this.a.b.am()
A.kD(this.f)},
$iah:1,
$ibF:1,
sje(a){return this.d=a},
sjf(a){return this.e=a},
sjg(a){return this.f=a},
sjd(a){return this.r=a}}
A.t5.prototype={
$0(){A.kD(this.a.d)},
$S:0}
A.t4.prototype={
$0(){var s=this.a.c
if(s!=null&&(s.a&30)===0)s.aD(null)},
$S:0}
A.kq.prototype={
a1(a){this.ga6().N(a)},
bj(a,b){this.ga6().aa(a,b)},
bE(){this.ga6().Z()}}
A.jF.prototype={
a1(a){this.ga6().bd(new A.bu(a))},
bj(a,b){this.ga6().bd(new A.eo(a,b))},
bE(){this.ga6().bd(B.y)}}
A.bJ.prototype={}
A.cD.prototype={}
A.a4.prototype={
gv(a){return(A.e_(this.a)^892482866)>>>0},
D(a,b){if(b==null)return!1
if(this===b)return!0
return b instanceof A.a4&&b.a===this.a}}
A.cA.prototype={
dO(){return this.w.i6(this)},
b1(){this.w.i7(this)},
b2(){this.w.i8(this)}}
A.fW.prototype={
u(){var s=this.b.u()
return s.J(new A.ql(this))}}
A.qm.prototype={
$2(a,b){var s=this.a
s.aa(a,b)
s.Z()},
$S:7}
A.ql.prototype={
$0(){this.a.a.aD(null)},
$S:1}
A.km.prototype={}
A.av.prototype={
ma(a){var s=this
if(a==null)return
s.r=a
if(a.c!=null){s.e=(s.e|128)>>>0
a.dB(s)}},
bt(a){this.a=A.jH(this.d,a,A.p(this).h("av.T"))},
dj(a){var s=this,r=s.e
if(a==null)s.e=(r&4294967263)>>>0
else s.e=(r|32)>>>0
s.b=A.jI(s.d,a)},
aJ(a){var s,r=this,q=r.e
if((q&8)!==0)return
r.e=(q+256|4)>>>0
if(a!=null)a.J(r.gbN())
if(q<256){s=r.r
if(s!=null)if(s.a===1)s.a=3}if((q&4)===0&&(r.e&64)===0)r.f6(r.gcS())},
ai(){return this.aJ(null)},
am(){var s=this,r=s.e
if((r&8)!==0)return
if(r>=256){r=s.e=r-256
if(r<256)if((r&128)!==0&&s.r.c!=null)s.r.dB(s)
else{r=(r&4294967291)>>>0
s.e=r
if((r&64)===0)s.f6(s.gcT())}}},
u(){var s=this,r=(s.e&4294967279)>>>0
s.e=r
if((r&8)===0)s.eQ()
r=s.f
return r==null?$.cJ():r},
eQ(){var s,r=this,q=r.e=(r.e|8)>>>0
if((q&128)!==0){s=r.r
if(s.a===1)s.a=3}if((q&64)===0)r.r=null
r.f=r.dO()},
N(a){var s=this.e
if((s&8)!==0)return
if(s<64)this.a1(a)
else this.bd(new A.bu(a))},
aa(a,b){var s
if(t.C.b(a))A.iV(a,b)
s=this.e
if((s&8)!==0)return
if(s<64)this.bj(a,b)
else this.bd(new A.eo(a,b))},
Z(){var s=this,r=s.e
if((r&8)!==0)return
r=(r|2)>>>0
s.e=r
if(r<64)s.bE()
else s.bd(B.y)},
b1(){},
b2(){},
dO(){return null},
bd(a){var s,r=this,q=r.r
if(q==null)q=r.r=new A.ez()
q.q(0,a)
s=r.e
if((s&128)===0){s=(s|128)>>>0
r.e=s
if(s<256)q.dB(r)}},
a1(a){var s=this,r=s.e
s.e=(r|64)>>>0
s.d.ds(s.a,a,A.p(s).h("av.T"))
s.e=(s.e&4294967231)>>>0
s.eS((r&4)!==0)},
bj(a,b){var s,r=this,q=r.e,p=new A.qH(r,a,b)
if((q&1)!==0){r.e=(q|16)>>>0
r.eQ()
s=r.f
if(s!=null&&s!==$.cJ())s.J(p)
else p.$0()}else{p.$0()
r.eS((q&4)!==0)}},
bE(){var s,r=this,q=new A.qG(r)
r.eQ()
r.e=(r.e|16)>>>0
s=r.f
if(s!=null&&s!==$.cJ())s.J(q)
else q.$0()},
f6(a){var s=this,r=s.e
s.e=(r|64)>>>0
a.$0()
s.e=(s.e&4294967231)>>>0
s.eS((r&4)!==0)},
eS(a){var s,r,q=this,p=q.e
if((p&128)!==0&&q.r.c==null){p=q.e=(p&4294967167)>>>0
s=!1
if((p&4)!==0)if(p<256){s=q.r
s=s==null?null:s.c==null
s=s!==!1}if(s){p=(p&4294967291)>>>0
q.e=p}}for(;;a=r){if((p&8)!==0){q.r=null
return}r=(p&4)!==0
if(a===r)break
q.e=(p^64)>>>0
if(r)q.b1()
else q.b2()
p=(q.e&4294967231)>>>0
q.e=p}if((p&128)!==0&&p<256)q.r.dB(q)},
$iac:1}
A.qH.prototype={
$0(){var s,r,q,p=this.a,o=p.e
if((o&8)!==0&&(o&16)===0)return
p.e=(o|64)>>>0
s=p.b
o=this.b
r=t.K
q=p.d
if(t.r.b(s))q.jr(s,o,this.c,r,t.l)
else q.ds(s,o,r)
p.e=(p.e&4294967231)>>>0},
$S:0}
A.qG.prototype={
$0(){var s=this.a,r=s.e
if((r&16)===0)return
s.e=(r|74)>>>0
s.d.h1(s.c)
s.e=(s.e&4294967231)>>>0},
$S:0}
A.eD.prototype={
B(a,b,c,d){return this.a.fn(a,d,c,b===!0)},
O(a){return this.B(a,null,null,null)},
az(a,b,c){return this.B(a,null,b,c)},
bq(a,b,c){return this.B(a,b,c,null)}}
A.jO.prototype={
gbs(){return this.a},
sbs(a){return this.a=a}}
A.bu.prototype={
h_(a){a.a1(this.b)}}
A.eo.prototype={
h_(a){a.bj(this.b,this.c)}}
A.r7.prototype={
h_(a){a.bE()},
gbs(){return null},
sbs(a){throw A.b(A.C("No events after a done."))}}
A.ez.prototype={
dB(a){var s=this,r=s.a
if(r===1)return
if(r>=1){s.a=1
return}A.kJ(new A.rU(s,a))
s.a=1},
q(a,b){var s=this,r=s.c
if(r==null)s.b=s.c=b
else{r.sbs(b)
s.c=b}}}
A.rU.prototype={
$0(){var s,r,q=this.a,p=q.a
q.a=0
if(p===3)return
s=q.b
r=s.gbs()
q.b=r
if(r==null)q.c=null
s.h_(this.b)},
$S:0}
A.ep.prototype={
bt(a){},
dj(a){},
aJ(a){var s=this.a
if(s>=0){this.a=s+2
if(a!=null)a.J(this.gbN())}},
ai(){return this.aJ(null)},
am(){var s=this,r=s.a-2
if(r<0)return
if(r===0){s.a=1
A.kJ(s.gi1())}else s.a=r},
u(){this.a=-1
this.c=null
return $.cJ()},
lL(){var s,r=this,q=r.a-1
if(q===0){r.a=-1
s=r.c
if(s!=null){r.c=null
r.b.h1(s)}}else r.a=q},
$iac:1}
A.bN.prototype={
gp(){if(this.c)return this.b
return null},
l(){var s,r=this,q=r.a
if(q!=null){if(r.c){s=new A.l($.o,t.B)
r.b=s
r.c=!1
q.am()
return s}throw A.b(A.C("Already waiting for next."))}return r.lp()},
lp(){var s,r,q=this,p=q.b
if(p!=null){s=new A.l($.o,t.B)
q.b=s
r=p.B(q.glD(),!0,q.glF(),q.glH())
if(q.b!=null)q.a=r
return s}return $.yH()},
u(){var s=this,r=s.a,q=s.b
s.b=null
if(r!=null){s.a=null
if(!s.c)q.aD(!1)
else s.c=!1
return r.u()}return $.cJ()},
lE(a){var s,r,q=this
if(q.a==null)return
s=q.b
q.b=a
q.c=!0
s.be(!0)
if(q.c){r=q.a
if(r!=null)r.ai()}},
lI(a,b){var s=this,r=s.a,q=s.b
s.b=s.a=null
if(r!=null)q.ab(new A.a2(a,b))
else q.T(new A.a2(a,b))},
lG(){var s=this,r=s.a,q=s.b
s.b=s.a=null
if(r!=null)q.bU(!1)
else q.hr(!1)}}
A.dn.prototype={
B(a,b,c,d){return A.xg(c,this.$ti.c)},
O(a){return this.B(a,null,null,null)},
az(a,b,c){return this.B(a,null,b,c)},
bq(a,b,c){return this.B(a,b,c,null)},
gaw(){return!0}}
A.bw.prototype={
B(a,b,c,d){var s=null,r=new A.hd(s,s,s,s,this.$ti.h("hd<1>"))
r.d=new A.rS(this,r)
return r.fn(a,d,c,b===!0)},
O(a){return this.B(a,null,null,null)},
az(a,b,c){return this.B(a,null,b,c)},
bq(a,b,c){return this.B(a,b,c,null)},
gaw(){return this.a}}
A.rS.prototype={
$0(){this.a.b.$1(this.b)},
$S:0}
A.hd.prototype={
mC(a){var s=this.b
if(s>=4)throw A.b(this.aq())
if((s&1)!==0)this.ga6().N(a)},
mz(a,b){var s=this.b
if(s>=4)throw A.b(this.aq())
if((s&1)!==0){s=this.ga6()
s.aa(a,b==null?B.t:b)}},
iM(){var s=this,r=s.b
if((r&4)!==0)return
if(r>=4)throw A.b(s.aq())
r|=4
s.b=r
if((r&1)!==0)s.ga6().Z()},
$ibY:1}
A.tC.prototype={
$0(){return this.a.ab(this.b)},
$S:0}
A.tB.prototype={
$2(a,b){A.Ck(this.a,this.b,new A.a2(a,b))},
$S:5}
A.tD.prototype={
$0(){return this.a.be(this.b)},
$S:0}
A.b6.prototype={
gaw(){return this.a.gaw()},
B(a,b,c,d){var s=A.p(this),r=$.o,q=b===!0?1:0,p=d!=null?32:0,o=A.jH(r,a,s.h("b6.T")),n=A.jI(r,d),m=c==null?A.u2():c
s=new A.et(this,o,n,r.b3(r,m,t.H),r,q|p,s.h("et<b6.S,b6.T>"))
s.x=this.a.az(s.gf7(),s.gf9(),s.gfb())
return s},
O(a){return this.B(a,null,null,null)},
az(a,b,c){return this.B(a,null,b,c)},
bq(a,b,c){return this.B(a,b,c,null)}}
A.et.prototype={
N(a){if((this.e&2)!==0)return
this.bS(a)},
aa(a,b){if((this.e&2)!==0)return
this.eK(a,b)},
b1(){var s=this.x
if(s!=null)s.ai()},
b2(){var s=this.x
if(s!=null)s.am()},
dO(){var s=this.x
if(s!=null){this.x=null
return s.u()}return null},
f8(a){this.w.hU(a,this)},
fc(a,b){this.aa(a,b)},
fa(){this.Z()}}
A.ce.prototype={
hU(a,b){var s,r,q,p=null
try{p=this.b.$1(a)}catch(q){s=A.E(q)
r=A.M(q)
A.xM(b,s,r)
return}if(p)b.N(a)}}
A.aK.prototype={
hU(a,b){var s,r,q,p=null
try{p=this.b.$1(a)}catch(q){s=A.E(q)
r=A.M(q)
A.xM(b,s,r)
return}b.N(p)}}
A.h6.prototype={
q(a,b){var s=this.a
if((s.e&2)!==0)A.r(A.C("Stream is already closed"))
s.bS(b)},
af(a,b){var s=b==null?A.ch(a):b
this.a.aa(a,s)},
n(){var s=this.a
if((s.e&2)!==0)A.r(A.C("Stream is already closed"))
s.hl()},
$iah:1}
A.eB.prototype={
N(a){if((this.e&2)!==0)throw A.b(A.C("Stream is already closed"))
this.bS(a)},
aa(a,b){if((this.e&2)!==0)throw A.b(A.C("Stream is already closed"))
this.eK(a,b)},
Z(){if((this.e&2)!==0)throw A.b(A.C("Stream is already closed"))
this.hl()},
b1(){var s=this.x
if(s!=null)s.ai()},
b2(){var s=this.x
if(s!=null)s.am()},
dO(){var s=this.x
if(s!=null){this.x=null
return s.u()}return null},
f8(a){var s,r,q,p
try{q=this.w
q===$&&A.T()
q.q(0,a)}catch(p){s=A.E(p)
r=A.M(p)
this.aa(s,r)}},
fc(a,b){var s,r,q,p
try{q=this.w
q===$&&A.T()
q.af(a,b)}catch(p){s=A.E(p)
r=A.M(p)
if(s===a)this.aa(a,b)
else this.aa(s,r)}},
fa(){var s,r,q,p
try{this.x=null
q=this.w
q===$&&A.T()
q.n()}catch(p){s=A.E(p)
r=A.M(p)
this.aa(s,r)}}}
A.c8.prototype={
gaw(){return this.b.gaw()},
B(a,b,c,d){var s=this.$ti,r=$.o,q=b===!0?1:0,p=d!=null?32:0,o=A.jH(r,a,s.y[1]),n=A.jI(r,d),m=c==null?A.u2():c,l=new A.eB(o,n,r.b3(r,m,t.H),r,q|p,s.h("eB<1,2>"))
l.w=this.a.$1(new A.h6(l))
l.x=this.b.az(l.gf7(),l.gf9(),l.gfb())
return l},
O(a){return this.B(a,null,null,null)},
az(a,b,c){return this.B(a,null,b,c)},
bq(a,b,c){return this.B(a,b,c,null)}}
A.kl.prototype={
bk(a){return this.a.$1(a)}}
A.tu.prototype={}
A.tt.prototype={}
A.tv.prototype={}
A.c7.prototype={
ov(a,b){return this.c3(this,a,b)},
h1(a){var s,r,q,p,o=this
try{q=o.c3(o,a,t.H)
return q}catch(p){s=A.E(p)
r=A.M(p)
o.bg(o,s,r)}},
ds(a,b,c){var s,r,q,p,o=this
try{q=o.dR(o,a,b,t.H,c)
return q}catch(p){s=A.E(p)
r=A.M(p)
o.bg(o,s,r)}},
jr(a,b,c,d,e){var s,r,q,p,o=this
try{q=o.ie(o,a,b,c,t.H,d,e)
return q}catch(p){s=A.E(p)
r=A.M(p)
o.bg(o,s,r)}},
iG(a,b){return new A.qb(this,this.b3(this,a,b),b)},
e3(a){return new A.qa(this,this.b3(this,a,t.H))},
iH(a,b){return new A.qc(this,this.c0(this,a,t.H,b),b)},
i(a,b){var s,r,q,p=this.ay
while(p!=null){s=p.b
r=s.i(0,b)
if(r!=null||s.F(b))return r
q=p.a.a
p=q==null?null:q.ay}return null},
gaU(){var s=this.a
s=s==null?null:s.b
return s==null?$.z8():s},
bg(a,b,c){var s,r,q,p,o,n,m,l=this.ax
if(l==null){A.D2(b,c)
return}s=l.a
n=s.a
n.toString
r=n
q=$.o
try{$.o=r
n=s.gaU()
l.b.$5(s,n,a,b,c)
$.o=q}catch(m){p=A.E(m)
o=A.M(m)
$.o=q
n=b===p?c:o
r.bg(s,p,n)}},
hN(a,b,c){var s,r,q=this.at
if(q==null)return A.D1(a,b,c)
s=q.a
r=s.gaU()
return q.b.$5(s,r,a,b,c)},
c3(a,b,c){var s,r,q,p=this.c
if(p==null){r=$.o
if(r===a)return b.$0()
s=r
$.o=a
try{r=b.$0()
return r}finally{$.o=s}}q=p.a
r=q.gaU()
return p.b.$1$4(q,r,a,b,c)},
dR(a,b,c,d,e){var s,r,q,p=this.d
if(p==null){r=$.o
if(r===a)return b.$1(c)
s=r
$.o=a
try{r=b.$1(c)
return r}finally{$.o=s}}q=p.a
r=q.gaU()
return p.b.$2$5(q,r,a,b,c,d,e)},
ie(a,b,c,d,e,f,g){var s,r,q,p=this.e
if(p==null){r=$.o
if(r===a)return b.$2(c,d)
s=r
$.o=a
try{r=b.$2(c,d)
return r}finally{$.o=s}}q=p.a
r=q.gaU()
return p.b.$3$6(q,r,a,b,c,d,e,f,g)},
b3(a,b,c){var s,r,q=this.f
if(q==null)return b
s=q.a
r=s.gaU()
return q.b.$1$4(s,r,a,b,c)},
c0(a,b,c,d){var s,r,q=this.r
if(q==null)return b
s=q.a
r=s.gaU()
return q.b.$2$4(s,r,a,b,c,d)},
cV(a,b,c,d,e){var s,r,q=this.w
if(q==null)return b
s=q.a
r=s.gaU()
return q.b.$3$4(s,r,a,b,c,d,e)},
lb(a,b,c){var s,r,q=this.x
if(q==null)return null
s=q.a
r=s.gaU()
return q.b.$5(s,r,a,b,c)},
bD(a,b){var s,r,q=this.y
if(q==null){A.vG(a,b)
return}s=q.a
r=s.gaU()
q.b.$4(s,r,a,b)},
hE(a,b,c){var s,r,q=this.z
if(q==null)return A.x0(b,B.f!==a?a.iG(c,t.H):c)
s=q.a
r=s.gaU()
return q.b.$5(s,r,a,b,c)}}
A.qb.prototype={
$0(){var s=this.a
return s.c3(s,this.b,this.c)},
$S(){return this.c.h("0()")}}
A.qa.prototype={
$0(){return this.a.h1(this.b)},
$S:0}
A.qc.prototype={
$1(a){return this.a.ds(this.b,a,this.c)},
$S(){return this.c.h("~(0)")}}
A.dh.prototype={}
A.tP.prototype={
$0(){A.ig(this.a,this.b)},
$S:0}
A.q9.prototype={}
A.cb.prototype={
gk(a){return this.a},
gE(a){return this.a===0},
ga3(){return new A.h8(this,A.p(this).h("h8<1>"))},
F(a){var s,r
if(typeof a=="string"&&a!=="__proto__"){s=this.b
return s==null?!1:s[a]!=null}else if(typeof a=="number"&&(a&1073741823)===a){r=this.c
return r==null?!1:r[a]!=null}else return this.hC(a)},
hC(a){var s=this.d
if(s==null)return!1
return this.bf(this.hz(s,a),a)>=0},
a7(a,b){b.ad(0,new A.rx(this))},
i(a,b){var s,r,q
if(typeof b=="string"&&b!=="__proto__"){s=this.b
r=s==null?null:A.xj(s,b)
return r}else if(typeof b=="number"&&(b&1073741823)===b){q=this.c
r=q==null?null:A.xj(q,b)
return r}else return this.hQ(b)},
hQ(a){var s,r,q=this.d
if(q==null)return null
s=this.hz(q,a)
r=this.bf(s,a)
return r<0?null:s[r+1]},
m(a,b,c){var s,r,q=this
if(typeof b=="string"&&b!=="__proto__"){s=q.b
q.hx(s==null?q.b=A.vl():s,b,c)}else if(typeof b=="number"&&(b&1073741823)===b){r=q.c
q.hx(r==null?q.c=A.vl():r,b,c)}else q.ig(b,c)},
ig(a,b){var s,r,q,p=this,o=p.d
if(o==null)o=p.d=A.vl()
s=p.bB(a)
r=o[s]
if(r==null){A.vm(o,s,[a,b]);++p.a
p.e=null}else{q=p.bf(r,a)
if(q>=0)r[q+1]=b
else{r.push(a,b);++p.a
p.e=null}}},
ad(a,b){var s,r,q,p,o,n=this,m=n.hy()
for(s=m.length,r=A.p(n).y[1],q=0;q<s;++q){p=m[q]
o=n.i(0,p)
b.$2(p,o==null?r.a(o):o)
if(m!==n.e)throw A.b(A.am(n))}},
hy(){var s,r,q,p,o,n,m,l,k,j,i=this,h=i.e
if(h!=null)return h
h=A.b1(i.a,null,!1,t.z)
s=i.b
r=0
if(s!=null){q=Object.getOwnPropertyNames(s)
p=q.length
for(o=0;o<p;++o){h[r]=q[o];++r}}n=i.c
if(n!=null){q=Object.getOwnPropertyNames(n)
p=q.length
for(o=0;o<p;++o){h[r]=+q[o];++r}}m=i.d
if(m!=null){q=Object.getOwnPropertyNames(m)
p=q.length
for(o=0;o<p;++o){l=m[q[o]]
k=l.length
for(j=0;j<k;j+=2){h[r]=l[j];++r}}}return i.e=h},
hx(a,b,c){if(a[b]==null){++this.a
this.e=null}A.vm(a,b,c)},
bB(a){return J.U(a)&1073741823},
hz(a,b){return a[this.bB(b)]},
bf(a,b){var s,r
if(a==null)return-1
s=a.length
for(r=0;r<s;r+=2)if(J.z(a[r],b))return r
return-1}}
A.rx.prototype={
$2(a,b){this.a.m(0,a,b)},
$S(){return A.p(this.a).h("~(1,2)")}}
A.dq.prototype={
bB(a){return A.kI(a)&1073741823},
bf(a,b){var s,r,q
if(a==null)return-1
s=a.length
for(r=0;r<s;r+=2){q=a[r]
if(q==null?b==null:q===b)return r}return-1}}
A.h1.prototype={
i(a,b){if(!this.w.$1(b))return null
return this.ku(b)},
m(a,b,c){this.kv(b,c)},
F(a){if(!this.w.$1(a))return!1
return this.kt(a)},
bB(a){return this.r.$1(a)&1073741823},
bf(a,b){var s,r,q
if(a==null)return-1
s=a.length
for(r=this.f,q=0;q<s;q+=2)if(r.$2(a[q],b))return q
return-1}}
A.r3.prototype={
$1(a){return this.a.b(a)},
$S:17}
A.h8.prototype={
gk(a){return this.a.a},
gE(a){return this.a.a===0},
gaO(a){return this.a.a!==0},
gA(a){var s=this.a
return new A.jU(s,s.hy(),this.$ti.h("jU<1>"))},
W(a,b){return this.a.F(b)}}
A.jU.prototype={
gp(){var s=this.d
return s==null?this.$ti.c.a(s):s},
l(){var s=this,r=s.b,q=s.c,p=s.a
if(r!==p.e)throw A.b(A.am(p))
else if(q>=r.length){s.d=null
return!1}else{s.d=r[q]
s.c=q+1
return!0}}}
A.hc.prototype={
i(a,b){if(!this.y.$1(b))return null
return this.kk(b)},
m(a,b,c){this.km(b,c)},
F(a){if(!this.y.$1(a))return!1
return this.kj(a)},
H(a,b){if(!this.y.$1(b))return null
return this.kl(b)},
dg(a){return this.x.$1(a)&1073741823},
cw(a,b){var s,r,q
if(a==null)return-1
s=a.length
for(r=this.w,q=0;q<s;++q)if(r.$2(a[q].a,b))return q
return-1}}
A.rQ.prototype={
$1(a){return this.a.b(a)},
$S:17}
A.cc.prototype={
lC(){return new A.cc(A.p(this).h("cc<1>"))},
gA(a){var s=this,r=new A.ew(s,s.r,A.p(s).h("ew<1>"))
r.c=s.e
return r},
gk(a){return this.a},
gE(a){return this.a===0},
gaO(a){return this.a!==0},
W(a,b){var s,r
if(b!=="__proto__"){s=this.b
if(s==null)return!1
return s[b]!=null}else{r=this.l2(b)
return r}},
l2(a){var s=this.d
if(s==null)return!1
return this.bf(s[this.bB(a)],a)>=0},
q(a,b){var s,r,q=this
if(typeof b=="string"&&b!=="__proto__"){s=q.b
return q.hw(s==null?q.b=A.vo():s,b)}else if(typeof b=="number"&&(b&1073741823)===b){r=q.c
return q.hw(r==null?q.c=A.vo():r,b)}else return q.kX(b)},
kX(a){var s,r,q=this,p=q.d
if(p==null)p=q.d=A.vo()
s=q.bB(a)
r=p[s]
if(r==null)p[s]=[q.eW(a)]
else{if(q.bf(r,a)>=0)return!1
r.push(q.eW(a))}return!0},
H(a,b){var s=this
if(typeof b=="string"&&b!=="__proto__")return s.hA(s.b,b)
else if(typeof b=="number"&&(b&1073741823)===b)return s.hA(s.c,b)
else return s.fl(b)},
fl(a){var s,r,q,p,o=this,n=o.d
if(n==null)return!1
s=o.bB(a)
r=n[s]
q=o.bf(r,a)
if(q<0)return!1
p=r.splice(q,1)[0]
if(0===r.length)delete n[s]
o.hB(p)
return!0},
aF(a){var s=this
if(s.a>0){s.b=s.c=s.d=s.e=s.f=null
s.a=0
s.eV()}},
hw(a,b){if(a[b]!=null)return!1
a[b]=this.eW(b)
return!0},
hA(a,b){var s
if(a==null)return!1
s=a[b]
if(s==null)return!1
this.hB(s)
delete a[b]
return!0},
eV(){this.r=this.r+1&1073741823},
eW(a){var s,r=this,q=new A.rR(a)
if(r.e==null)r.e=r.f=q
else{s=r.f
s.toString
q.c=s
r.f=s.b=q}++r.a
r.eV()
return q},
hB(a){var s=this,r=a.c,q=a.b
if(r==null)s.e=q
else r.b=q
if(q==null)s.f=r
else q.c=r;--s.a
s.eV()},
bB(a){return J.U(a)&1073741823},
bf(a,b){var s,r
if(a==null)return-1
s=a.length
for(r=0;r<s;++r)if(J.z(a[r].a,b))return r
return-1}}
A.rR.prototype={}
A.ew.prototype={
gp(){var s=this.d
return s==null?this.$ti.c.a(s):s},
l(){var s=this,r=s.c,q=s.a
if(s.b!==q.r)throw A.b(A.am(q))
else if(r==null){s.d=null
return!1}else{s.d=r.a
s.c=r.b
return!0}}}
A.nt.prototype={
$2(a,b){this.a.m(0,this.b.a(a),this.c.a(b))},
$S:132}
A.d0.prototype={
W(a,b){return!1},
gA(a){var s=this
return new A.k0(s,s.a,s.c,s.$ti.h("k0<1>"))},
gk(a){return this.b},
aF(a){var s,r,q,p=this;++p.a
if(p.b===0)return
s=p.c
s.toString
r=s
do{q=r.b
q.toString
r.b=r.c=r.a=null
if(q!==s){r=q
continue}else break}while(!0)
p.c=null
p.b=0},
gah(a){var s
if(this.b===0)throw A.b(A.C("No such element"))
s=this.c
s.toString
return s},
gaP(a){var s
if(this.b===0)throw A.b(A.C("No such element"))
s=this.c.c
s.toString
return s},
gE(a){return this.b===0},
dL(a,b,c){var s,r,q=this
if(b.a!=null)throw A.b(A.C("LinkedListEntry is already in a LinkedList"));++q.a
b.a=q
s=q.b
if(s===0){b.b=b
q.c=b.c=b
q.b=s+1
return}r=a.c
r.toString
b.c=r
b.b=a
a.c=r.b=b
q.b=s+1},
fp(a){var s,r,q=this;++q.a
s=a.b
s.c=a.c
a.c.b=s
r=--q.b
a.a=a.b=a.c=null
if(r===0)q.c=null
else if(a===q.c)q.c=s}}
A.k0.prototype={
gp(){var s=this.c
return s==null?this.$ti.c.a(s):s},
l(){var s=this,r=s.a
if(s.b!==r.a)throw A.b(A.am(s))
if(r.b!==0)r=s.e&&s.d===r.gah(0)
else r=!0
if(r){s.c=null
return!1}s.e=!0
r=s.d
s.c=r
s.d=r.b
return!0}}
A.aG.prototype={
gdl(){var s=this.a
if(s==null||this===s.gah(0))return null
return this.c}}
A.y.prototype={
gA(a){return new A.as(a,this.gk(a),A.ba(a).h("as<y.E>"))},
X(a,b){return this.i(a,b)},
gE(a){return this.gk(a)===0},
gaO(a){return!this.gE(a)},
gah(a){if(this.gk(a)===0)throw A.b(A.bV())
return this.i(a,0)},
W(a,b){var s,r=this.gk(a)
for(s=0;s<r;++s){if(J.z(this.i(a,s),b))return!0
if(r!==this.gk(a))throw A.b(A.am(a))}return!1},
b9(a,b,c){return new A.a8(a,b,A.ba(a).h("@<y.E>").I(c).h("a8<1,2>"))},
aT(a,b){return A.bI(a,b,null,A.ba(a).h("y.E"))},
bO(a,b){return A.bI(a,0,A.bz(b,"count",t.S),A.ba(a).h("y.E"))},
q(a,b){var s=this.gk(a)
this.sk(a,s+1)
this.m(a,s,b)},
e5(a,b){return new A.ae(a,A.ba(a).h("@<y.E>").I(b).h("ae<1,2>"))},
cL(a,b){var s=b==null?A.Dq():b
A.j4(a,0,this.gk(a)-1,s)},
k6(a,b,c){A.aN(b,c,this.gk(a))
return A.bI(a,b,c,A.ba(a).h("y.E"))},
fG(a,b,c,d){var s,r=d==null?A.ba(a).h("y.E").a(d):d
A.aN(b,c,this.gk(a))
for(s=b;s<c;++s)this.m(a,s,r)},
R(a,b,c,d,e){var s,r,q,p,o
A.aN(b,c,this.gk(a))
s=c-b
if(s===0)return
A.aH(e,"skipCount")
if(t.j.b(d)){r=e
q=d}else{q=J.kS(d,e).ca(0,!1)
r=0}p=J.aa(q)
if(r+s>p.gk(q))throw A.b(A.wp())
if(r<b)for(o=s-1;o>=0;--o)this.m(a,b+o,p.i(q,r+o))
else for(o=0;o<s;++o)this.m(a,b+o,p.i(q,r+o))},
aj(a,b,c,d){return this.R(a,b,c,d,0)},
cg(a,b,c){var s,r
if(t.j.b(c))this.aj(a,b,b+c.length,c)
else for(s=J.a0(c);s.l();b=r){r=b+1
this.m(a,b,s.gp())}},
j(a){return A.nn(a,"[","]")},
$ix:1,
$im:1,
$it:1}
A.F.prototype={
bl(a,b,c){var s=A.p(this)
return A.wy(this,s.h("F.K"),s.h("F.V"),b,c)},
ad(a,b){var s,r,q,p
for(s=J.a0(this.ga3()),r=A.p(this).h("F.V");s.l();){q=s.gp()
p=this.i(0,q)
b.$2(q,p==null?r.a(p):p)}},
gbm(){return J.dE(this.ga3(),new A.nx(this),A.p(this).h("K<F.K,F.V>"))},
cA(a,b,c,d){var s,r,q,p,o,n=A.S(c,d)
for(s=J.a0(this.ga3()),r=A.p(this).h("F.V");s.l();){q=s.gp()
p=this.i(0,q)
o=b.$2(q,p==null?r.a(p):p)
n.m(0,o.a,o.b)}return n},
F(a){return J.w1(this.ga3(),a)},
gk(a){return J.aL(this.ga3())},
gE(a){return J.kR(this.ga3())},
j(a){return A.ny(this)},
$ia3:1}
A.nx.prototype={
$1(a){var s=this.a,r=s.i(0,a)
if(r==null)r=A.p(s).h("F.V").a(r)
return new A.K(a,r,A.p(s).h("K<F.K,F.V>"))},
$S(){return A.p(this.a).h("K<F.K,F.V>(F.K)")}}
A.nz.prototype={
$2(a,b){var s,r=this.a
if(!r.a)this.b.a+=", "
r.a=!1
r=this.b
s=A.q(a)
r.a=(r.a+=s)+": "
s=A.q(b)
r.a+=s},
$S:41}
A.kt.prototype={}
A.fr.prototype={
bl(a,b,c){return this.a.bl(0,b,c)},
i(a,b){return this.a.i(0,b)},
F(a){return this.a.F(a)},
ad(a,b){this.a.ad(0,b)},
gE(a){var s=this.a
return s.gE(s)},
gk(a){var s=this.a
return s.gk(s)},
ga3(){return this.a.ga3()},
j(a){return this.a.j(0)},
gbm(){return this.a.gbm()},
cA(a,b,c,d){return this.a.cA(0,b,c,d)},
$ia3:1}
A.de.prototype={
bl(a,b,c){return new A.de(this.a.bl(0,b,c),b.h("@<0>").I(c).h("de<1,2>"))}}
A.fp.prototype={
gA(a){var s=this
return new A.k1(s,s.c,s.d,s.b,s.$ti.h("k1<1>"))},
gE(a){return this.b===this.c},
gk(a){return(this.c-this.b&this.a.length-1)>>>0},
X(a,b){var s,r=this
A.A1(b,r.gk(0),r,null,null)
s=r.a
s=s[(r.b+b&s.length-1)>>>0]
return s==null?r.$ti.c.a(s):s},
H(a,b){var s,r=this
for(s=r.b;s!==r.c;s=(s+1&r.a.length-1)>>>0)if(J.z(r.a[s],b)){r.fl(s);++r.d
return!0}return!1},
j(a){return A.nn(this,"{","}")},
fl(a){var s,r,q,p=this,o=p.a,n=o.length-1,m=p.b,l=p.c
if((a-m&n)>>>0<(l-a&n)>>>0){for(s=a;s!==m;s=r){r=(s-1&n)>>>0
o[s]=o[r]}o[m]=null
p.b=(m+1&n)>>>0
return(a+1&n)>>>0}else{m=p.c=(l-1&n)>>>0
for(s=a;s!==m;s=q){q=(s+1&n)>>>0
o[s]=o[q]}o[m]=null
return a}}}
A.k1.prototype={
gp(){var s=this.e
return s==null?this.$ti.c.a(s):s},
l(){var s,r=this,q=r.a
if(r.c!==q.d)A.r(A.am(q))
s=r.d
if(s===r.b){r.e=null
return!1}q=q.a
r.e=q[s]
r.d=(s+1&q.length-1)>>>0
return!0}}
A.cu.prototype={
gE(a){return this.gk(this)===0},
gaO(a){return this.gk(this)!==0},
a7(a,b){var s
for(s=J.a0(b);s.l();)this.q(0,s.gp())},
cF(a){var s=this.dt(0)
s.a7(0,a)
return s},
b9(a,b,c){return new A.bT(this,b,A.p(this).h("@<1>").I(c).h("bT<1,2>"))},
j(a){return A.nn(this,"{","}")},
bO(a,b){return A.wY(this,b,A.p(this).c)},
aT(a,b){return A.wR(this,b,A.p(this).c)},
X(a,b){var s,r
A.aH(b,"index")
s=this.gA(this)
for(r=b;s.l();){if(r===0)return s.gp();--r}throw A.b(A.ip(b,b-r,this,null,"index"))},
$ix:1,
$im:1,
$ibr:1}
A.hp.prototype={
dt(a){var s=this.lC()
s.a7(0,this)
return s}}
A.hy.prototype={}
A.jY.prototype={
i(a,b){var s,r=this.b
if(r==null)return this.c.i(0,b)
else if(typeof b!="string")return null
else{s=r[b]
return typeof s=="undefined"?this.lQ(b):s}},
gk(a){return this.b==null?this.c.a:this.dI().length},
gE(a){return this.gk(0)===0},
ga3(){if(this.b==null){var s=this.c
return new A.b_(s,A.p(s).h("b_<1>"))}return new A.jZ(this)},
F(a){if(this.b==null)return this.c.F(a)
return Object.prototype.hasOwnProperty.call(this.a,a)},
ad(a,b){var s,r,q,p,o=this
if(o.b==null)return o.c.ad(0,b)
s=o.dI()
for(r=0;r<s.length;++r){q=s[r]
p=o.b[q]
if(typeof p=="undefined"){p=A.tE(o.a[q])
o.b[q]=p}b.$2(q,p)
if(s!==o.c)throw A.b(A.am(o))}},
dI(){var s=this.c
if(s==null)s=this.c=A.u(Object.keys(this.a),t.s)
return s},
lQ(a){var s
if(!Object.prototype.hasOwnProperty.call(this.a,a))return null
s=A.tE(this.a[a])
return this.b[a]=s}}
A.jZ.prototype={
gk(a){return this.a.gk(0)},
X(a,b){var s=this.a
return s.b==null?s.ga3().X(0,b):s.dI()[b]},
gA(a){var s=this.a
if(s.b==null){s=s.ga3()
s=s.gA(s)}else{s=s.dI()
s=new J.dF(s,s.length,A.a5(s).h("dF<1>"))}return s},
W(a,b){return this.a.F(b)}}
A.rJ.prototype={
n(){var s,r,q=this
q.kw()
s=q.a
r=s.a
s.a=""
s=q.c.a
s.N(A.y0(r.charCodeAt(0)==0?r:r,q.b))
s.Z()}}
A.tp.prototype={
$0(){var s,r
try{s=new TextDecoder("utf-8",{fatal:true})
return s}catch(r){}return null},
$S:32}
A.to.prototype={
$0(){var s,r
try{s=new TextDecoder("utf-8",{fatal:false})
return s}catch(r){}return null},
$S:32}
A.hO.prototype={
gbL(){return"us-ascii"},
b8(a){return B.aJ.av(a)},
aI(a){var s=B.a0.av(a)
return s},
gd4(){return B.a0}}
A.ks.prototype={
av(a){var s,r,q,p=A.aN(0,null,a.length),o=new Uint8Array(p)
for(s=~this.a,r=0;r<p;++r){q=a.charCodeAt(r)
if((q&s)!==0)throw A.b(A.aW(a,"string","Contains invalid characters."))
o[r]=q}return o},
bc(a){return new A.th(new A.jJ(a),this.a)}}
A.hQ.prototype={}
A.th.prototype={
n(){this.a.a.a.Z()},
ae(a,b,c,d){var s,r,q,p,o
A.aN(b,c,a.length)
for(s=~this.b,r=b;r<c;++r){q=a.charCodeAt(r)
if((q&s)!==0)throw A.b(A.H("Source contains invalid character with code point: "+q+".",null))}s=new A.bn(a)
p=s.gk(0)
A.aN(b,c,p)
s=A.an(s.k6(s,b,c),t.V.h("y.E"))
o=this.a.a.a
o.N(s)
if(d)o.Z()}}
A.kr.prototype={
av(a){var s,r,q,p=A.aN(0,null,a.length)
for(s=~this.b,r=0;r<p;++r){q=a[r]
if((q&s)!==0){if(!this.a)throw A.b(A.ai("Invalid value in input: "+q,null,null))
return this.l3(a,0,p)}}return A.bH(a,0,p)},
l3(a,b,c){var s,r,q,p
for(s=~this.b,r=b,q="";r<c;++r){p=a[r]
q+=A.aQ((p&s)!==0?65533:p)}return q.charCodeAt(0)==0?q:q},
bk(a){return this.hj(a)}}
A.hP.prototype={
bc(a){var s=new A.ds(a)
if(this.a)return new A.ra(new A.kv(new A.cF(!1),s,new A.Z("")))
else return new A.rX(s)}}
A.ra.prototype={
n(){this.a.n()},
q(a,b){this.ae(b,0,J.aL(b),!1)},
ae(a,b,c,d){var s,r,q=J.aa(a)
A.aN(b,c,q.gk(a))
for(s=this.a,r=b;r<c;++r)if((q.i(a,r)&4294967168)>>>0!==0){if(r>b)s.ae(a,b,r,!1)
s.ae(B.bp,0,3,!1)
b=r+1}if(b<c)s.ae(a,b,c,!1)}}
A.rX.prototype={
n(){this.a.a.a.Z()},
q(a,b){var s,r
for(s=J.aa(b),r=0;r<s.gk(b);++r)if((s.i(b,r)&4294967168)>>>0!==0)throw A.b(A.ai("Source contains non-ASCII bytes.",null,null))
this.a.a.a.N(A.bH(b,0,null))}}
A.l6.prototype={
oc(a0,a1,a2){var s,r,q,p,o,n,m,l,k,j,i,h,g,f,e,d,c,b,a="Invalid base64 encoding length "
a2=A.aN(a1,a2,a0.length)
s=$.yU()
for(r=a1,q=r,p=null,o=-1,n=-1,m=0;r<a2;r=l){l=r+1
k=a0.charCodeAt(r)
if(k===37){j=l+2
if(j<=a2){i=A.uf(a0.charCodeAt(l))
h=A.uf(a0.charCodeAt(l+1))
g=i*16+h-(h&256)
if(g===37)g=-1
l=j}else g=-1}else g=k
if(0<=g&&g<=127){f=s[g]
if(f>=0){g=u.U.charCodeAt(f)
if(g===k)continue
k=g}else{if(f===-1){if(o<0){e=p==null?null:p.a.length
if(e==null)e=0
o=e+(r-q)
n=r}++m
if(k===61)continue}k=g}if(f!==-2){if(p==null){p=new A.Z("")
e=p}else e=p
e.a+=B.a.t(a0,q,r)
d=A.aQ(k)
e.a+=d
q=l
continue}}throw A.b(A.ai("Invalid base64 data",a0,r))}if(p!=null){e=B.a.t(a0,q,a2)
e=p.a+=e
d=e.length
if(o>=0)A.w5(a0,n,a2,o,m,d)
else{c=B.b.aS(d-1,4)+1
if(c===1)throw A.b(A.ai(a,a0,a2))
while(c<4){e+="="
p.a=e;++c}}e=p.a
return B.a.c9(a0,a1,a2,e.charCodeAt(0)==0?e:e)}b=a2-a1
if(o>=0)A.w5(a0,n,a2,o,m,b)
else{c=B.b.aS(b,4)
if(c===1)throw A.b(A.ai(a,a0,a2))
if(c>1)a0=B.a.c9(a0,a2,a2,c===2?"==":"=")}return a0}}
A.hU.prototype={
bc(a){return new A.qn(a,new A.qF(u.U))}}
A.qy.prototype={
iO(a){return new Uint8Array(a)},
nh(a,b,c,d){var s,r=this,q=(r.a&3)+(c-b),p=B.b.U(q,3),o=p*4
if(d&&q-p*3>0)o+=4
s=r.iO(o)
r.a=A.Be(r.b,a,b,c,d,s,0,r.a)
if(o>0)return s
return null}}
A.qF.prototype={
iO(a){var s=this.c
if(s==null||s.length<a)s=this.c=new Uint8Array(a)
return J.cL(B.e.gau(s),s.byteOffset,a)}}
A.qz.prototype={
q(a,b){this.hD(b,0,J.aL(b),!1)},
n(){this.hD(B.bu,0,0,!0)}}
A.qn.prototype={
hD(a,b,c,d){var s=this.b.nh(a,b,c,d)
if(s!=null)this.a.a.N(A.bH(s,0,null))
if(d)this.a.a.Z()}}
A.ln.prototype={}
A.jJ.prototype={
q(a,b){this.a.a.N(b)},
n(){this.a.a.Z()}}
A.jK.prototype={
q(a,b){var s,r,q=this,p=q.b,o=q.c,n=J.aa(b)
if(n.gk(b)>p.length-o){p=q.b
s=n.gk(b)+p.length-1
s|=B.b.a2(s,1)
s|=s>>>2
s|=s>>>4
s|=s>>>8
r=new Uint8Array((((s|s>>>16)>>>0)+1)*2)
p=q.b
B.e.aj(r,0,p.length,p)
q.b=r}p=q.b
o=q.c
B.e.aj(p,o,o+n.gk(b),b)
q.c=q.c+n.gk(b)},
n(){this.a.$1(B.e.bR(this.b,0,this.c))}}
A.i4.prototype={}
A.dl.prototype={
q(a,b){this.b.q(0,b)},
af(a,b){A.bz(a,"error",t.K)
this.a.af(a,b)},
n(){this.b.n()},
$iah:1}
A.i5.prototype={}
A.af.prototype={
bc(a){throw A.b(A.Q("This converter does not support chunked conversions: "+this.j(0)))},
bk(a){return new A.c8(new A.lU(this),a,t.fM.I(A.p(this).h("af.T")).h("c8<1,2>"))}}
A.lU.prototype={
$1(a){return new A.dl(a,this.a.bc(a))},
$S:156}
A.cW.prototype={
mQ(a){return this.gd4().bk(a).nx(0,new A.Z(""),new A.mz(),t.of).aK(new A.mA(),t.N)}}
A.mz.prototype={
$2(a,b){a.a+=b
return a},
$S:164}
A.mA.prototype={
$1(a){var s=a.a
return s.charCodeAt(0)==0?s:s},
$S:57}
A.fn.prototype={
j(a){var s=A.ie(this.a)
return(this.b!=null?"Converting object to an encodable object failed:":"Converting object did not return an encodable object:")+" "+s}}
A.iw.prototype={
j(a){return"Cyclic error in JSON stringify"}}
A.nq.prototype={
c5(a,b){var s=A.y0(a,this.gd4().a)
return s},
aI(a){return this.c5(a,null)},
fE(a,b){var s=A.BA(a,this.gni().b,null)
return s},
b8(a){return this.fE(a,null)},
gni(){return B.bm},
gd4(){return B.bl}}
A.iy.prototype={
bc(a){return new A.rK(null,this.b,new A.ds(a))}}
A.rK.prototype={
q(a,b){var s,r,q,p=this
if(p.d)throw A.b(A.C("Only one call to add allowed"))
p.d=!0
s=p.c
r=new A.Z("")
q=new A.ta(r,s)
A.xm(b,q,p.b,p.a)
if(r.a.length!==0)q.f3()
s.n()},
n(){}}
A.ix.prototype={
bc(a){return new A.rJ(this.a,a,new A.Z(""))}}
A.rM.prototype={
jx(a){var s,r,q,p,o,n=this,m=a.length
for(s=0,r=0;r<m;++r){q=a.charCodeAt(r)
if(q>92){if(q>=55296){p=q&64512
if(p===55296){o=r+1
o=!(o<m&&(a.charCodeAt(o)&64512)===56320)}else o=!1
if(!o)if(p===56320){p=r-1
p=!(p>=0&&(a.charCodeAt(p)&64512)===55296)}else p=!1
else p=!0
if(p){if(r>s)n.ez(a,s,r)
s=r+1
n.a5(92)
n.a5(117)
n.a5(100)
p=q>>>8&15
n.a5(p<10?48+p:87+p)
p=q>>>4&15
n.a5(p<10?48+p:87+p)
p=q&15
n.a5(p<10?48+p:87+p)}}continue}if(q<32){if(r>s)n.ez(a,s,r)
s=r+1
n.a5(92)
switch(q){case 8:n.a5(98)
break
case 9:n.a5(116)
break
case 10:n.a5(110)
break
case 12:n.a5(102)
break
case 13:n.a5(114)
break
default:n.a5(117)
n.a5(48)
n.a5(48)
p=q>>>4&15
n.a5(p<10?48+p:87+p)
p=q&15
n.a5(p<10?48+p:87+p)
break}}else if(q===34||q===92){if(r>s)n.ez(a,s,r)
s=r+1
n.a5(92)
n.a5(q)}}if(s===0)n.aB(a)
else if(s<m)n.ez(a,s,m)},
eR(a){var s,r,q,p
for(s=this.a,r=s.length,q=0;q<r;++q){p=s[q]
if(a==null?p==null:a===p)throw A.b(new A.iw(a,null))}s.push(a)},
ey(a){var s,r,q,p,o=this
if(o.jw(a))return
o.eR(a)
try{s=o.b.$1(a)
if(!o.jw(s)){q=A.ws(a,null,o.gi2())
throw A.b(q)}o.a.pop()}catch(p){r=A.E(p)
q=A.ws(a,r,o.gi2())
throw A.b(q)}},
jw(a){var s,r=this
if(typeof a=="number"){if(!isFinite(a))return!1
r.oO(a)
return!0}else if(a===!0){r.aB("true")
return!0}else if(a===!1){r.aB("false")
return!0}else if(a==null){r.aB("null")
return!0}else if(typeof a=="string"){r.aB('"')
r.jx(a)
r.aB('"')
return!0}else if(t.j.b(a)){r.eR(a)
r.oM(a)
r.a.pop()
return!0}else if(t.av.b(a)){r.eR(a)
s=r.oN(a)
r.a.pop()
return s}else return!1},
oM(a){var s,r,q=this
q.aB("[")
s=J.aa(a)
if(s.gaO(a)){q.ey(s.i(a,0))
for(r=1;r<s.gk(a);++r){q.aB(",")
q.ey(s.i(a,r))}}q.aB("]")},
oN(a){var s,r,q,p,o=this,n={}
if(a.gE(a)){o.aB("{}")
return!0}s=a.gk(a)*2
r=A.b1(s,null,!1,t.X)
q=n.a=0
n.b=!0
a.ad(0,new A.rN(n,r))
if(!n.b)return!1
o.aB("{")
for(p='"';q<s;q+=2,p=',"'){o.aB(p)
o.jx(A.ak(r[q]))
o.aB('":')
o.ey(r[q+1])}o.aB("}")
return!0}}
A.rN.prototype={
$2(a,b){var s,r,q,p
if(typeof a!="string")this.a.b=!1
s=this.b
r=this.a
q=r.a
p=r.a=q+1
s[q]=a
r.a=p+1
s[p]=b},
$S:41}
A.rL.prototype={
gi2(){var s=this.c
return s instanceof A.Z?s.j(0):null},
oO(a){this.c.ex(B.ab.j(a))},
aB(a){this.c.ex(a)},
ez(a,b,c){this.c.ex(B.a.t(a,b,c))},
a5(a){this.c.a5(a)}}
A.iz.prototype={
gbL(){return"iso-8859-1"},
b8(a){return B.bn.av(a)},
aI(a){var s=B.ac.av(a)
return s},
gd4(){return B.ac}}
A.iB.prototype={}
A.iA.prototype={
bc(a){var s=new A.ds(a)
if(!this.a)return new A.k_(s)
return new A.rO(s)}}
A.k_.prototype={
n(){this.a.a.a.Z()
this.a=null},
q(a,b){this.ae(b,0,J.aL(b),!1)},
hq(a,b,c,d){var s=this.a
s.toString
s.a.a.N(A.bH(a,b,c))},
ae(a,b,c,d){A.aN(b,c,J.aL(a))
if(b===c)return
if(!t.p.b(a))A.BB(a,b,c)
this.hq(a,b,c,!1)}}
A.rO.prototype={
ae(a,b,c,d){var s,r,q,p,o="Stream is already closed",n=J.aa(a)
A.aN(b,c,n.gk(a))
for(s=b;s<c;++s){r=n.i(a,s)
if(r>255||r<0){if(s>b){q=this.a
q.toString
p=A.bH(a,b,s)
q=q.a.a
if((q.e&2)!==0)A.r(A.C(o))
q.bS(p)}q=this.a
q.toString
p=A.bH(B.bq,0,1)
q=q.a.a
if((q.e&2)!==0)A.r(A.C(o))
q.bS(p)
b=s+1}}if(b<c)this.hq(a,b,c,!1)}}
A.nr.prototype={
bk(a){return new A.c8(A.Ds(),a,t.it)}}
A.rP.prototype={
ae(a,b,c,d){var s=this
c=A.aN(b,c,a.length)
if(b<c){if(s.d){if(a.charCodeAt(b)===10)++b
s.d=!1}s.kR(a,b,c,d)}if(d)s.n()},
n(){var s=this,r=s.b
if(r!=null)s.a.a.a.N(s.fs(r,""))
s.a.a.a.Z()},
kR(a,b,c,d){var s,r,q,p,o,n,m,l,k=this,j=k.b
for(s=k.a.a.a,r=b,q=r,p=0;r<c;++r,p=o){o=a.charCodeAt(r)
if(o!==13){if(o!==10)continue
if(p===13){q=r+1
continue}}n=B.a.t(a,q,r)
if(j!=null){n=k.fs(j,n)
j=null}if((s.e&2)!==0)A.r(A.C("Stream is already closed"))
s.bS(n)
q=r+1}if(q<c){m=B.a.t(a,q,c)
if(d){s.N(j!=null?k.fs(j,m):m)
return}if(j==null)k.b=m
else{l=k.c
if(l==null)l=k.c=new A.Z("")
if(j.length!==0){l.a+=j
k.b=""}l.a+=m}}else k.d=p===13},
fs(a,b){var s,r
this.b=null
if(a.length!==0)return a+b
s=this.c
r=s.a+=b
s.a=""
return r.charCodeAt(0)==0?r:r}}
A.ev.prototype={
af(a,b){this.e.af(a,b)},
$iah:1}
A.jg.prototype={
q(a,b){this.ae(b,0,b.length,!1)}}
A.ta.prototype={
a5(a){var s=this.a,r=A.aQ(a)
if((s.a+=r).length>16)this.f3()},
ex(a){if(this.a.a.length!==0)this.f3()
this.b.q(0,a)},
f3(){var s=this.a,r=s.a
s.a=""
this.b.q(0,r.charCodeAt(0)==0?r:r)}}
A.hs.prototype={
n(){},
ae(a,b,c,d){var s,r,q
if(b!==0||c!==a.length)for(s=this.a,r=b;r<c;++r){q=A.aQ(a.charCodeAt(r))
s.a+=q}else this.a.a+=a
if(d)this.n()},
q(a,b){this.a.a+=b}}
A.ds.prototype={
q(a,b){this.a.a.N(b)},
ae(a,b,c,d){var s=b===0&&c===a.length,r=this.a.a
if(s)r.N(a)
else r.N(B.a.t(a,b,c))
if(d)r.Z()},
n(){this.a.a.Z()}}
A.kv.prototype={
n(){var s,r,q,p=this.c
this.a.nw(p)
s=p.a
r=this.b
if(s.length!==0){q=s.charCodeAt(0)==0?s:s
p.a=""
r.ae(q,0,q.length,!0)}else r.n()},
q(a,b){this.ae(b,0,J.aL(b),!1)},
ae(a,b,c,d){var s,r=this,q=r.c,p=r.a.cP(a,b,c,!1)
p=q.a+=p
if(p.length!==0){s=p.charCodeAt(0)==0?p:p
r.b.ae(s,0,s.length,d)
q.a=""
return}if(d)r.n()}}
A.jt.prototype={
gbL(){return"utf-8"},
aI(a){return new A.cF(!1).cP(a,0,null,!0)},
b8(a){return B.o.av(a)},
gd4(){return B.aE}}
A.jv.prototype={
av(a){var s,r,q=A.aN(0,null,a.length)
if(q===0)return new Uint8Array(0)
s=new Uint8Array(q*3)
r=new A.kw(s)
if(r.hL(a,0,q)!==q)r.dW()
return B.e.bR(s,0,r.b)},
bc(a){return new A.tq(new A.jJ(a),new Uint8Array(1024))}}
A.kw.prototype={
dW(){var s=this,r=s.c,q=s.b,p=s.b=q+1
r.$flags&2&&A.A(r)
r[q]=239
q=s.b=p+1
r[p]=191
s.b=q+1
r[q]=189},
iy(a,b){var s,r,q,p,o=this
if((b&64512)===56320){s=65536+((a&1023)<<10)|b&1023
r=o.c
q=o.b
p=o.b=q+1
r.$flags&2&&A.A(r)
r[q]=s>>>18|240
q=o.b=p+1
r[p]=s>>>12&63|128
p=o.b=q+1
r[q]=s>>>6&63|128
o.b=p+1
r[p]=s&63|128
return!0}else{o.dW()
return!1}},
hL(a,b,c){var s,r,q,p,o,n,m,l,k=this
if(b!==c&&(a.charCodeAt(c-1)&64512)===55296)--c
for(s=k.c,r=s.$flags|0,q=s.length,p=b;p<c;++p){o=a.charCodeAt(p)
if(o<=127){n=k.b
if(n>=q)break
k.b=n+1
r&2&&A.A(s)
s[n]=o}else{n=o&64512
if(n===55296){if(k.b+4>q)break
m=p+1
if(k.iy(o,a.charCodeAt(m)))p=m}else if(n===56320){if(k.b+3>q)break
k.dW()}else if(o<=2047){n=k.b
l=n+1
if(l>=q)break
k.b=l
r&2&&A.A(s)
s[n]=o>>>6|192
k.b=l+1
s[l]=o&63|128}else{n=k.b
if(n+2>=q)break
l=k.b=n+1
r&2&&A.A(s)
s[n]=o>>>12|224
n=k.b=l+1
s[l]=o>>>6&63|128
k.b=n+1
s[n]=o&63|128}}}return p}}
A.tq.prototype={
n(){if(this.a!==0){this.ae("",0,0,!0)
return}this.d.a.a.Z()},
ae(a,b,c,d){var s,r,q,p,o,n=this
n.b=0
s=b===c
if(s&&!d)return
r=n.a
if(r!==0){if(n.iy(r,!s?a.charCodeAt(b):0))++b
n.a=0}s=n.d
r=n.c
q=c-1
p=r.length-3
do{b=n.hL(a,b,c)
o=d&&b===c
if(b===q&&(a.charCodeAt(b)&64512)===55296){if(d&&n.b<p)n.dW()
else n.a=a.charCodeAt(b);++b}s.q(0,B.e.bR(r,0,n.b))
if(o)s.n()
n.b=0}while(b<c)
if(d)n.n()}}
A.ju.prototype={
bc(a){return new A.kv(new A.cF(this.a),new A.ds(a),new A.Z(""))},
bk(a){return this.hj(a)}}
A.cF.prototype={
cP(a,b,c,d){var s,r,q,p,o,n,m=this,l=A.aN(b,c,J.aL(a))
if(b===l)return""
if(a instanceof Uint8Array){s=a
r=s
q=0}else{r=A.C8(a,b,l)
l-=b
q=b
b=0}if(d&&l-b>=15){p=m.a
o=A.C7(p,r,b,l)
if(o!=null){if(!p)return o
if(o.indexOf("\ufffd")<0)return o}}o=m.f0(r,b,l,d)
p=m.b
if((p&1)!==0){n=A.xK(p)
m.b=0
throw A.b(A.ai(n,a,q+m.c))}return o},
f0(a,b,c,d){var s,r,q=this
if(c-b>1000){s=B.b.U(b+c,2)
r=q.f0(a,b,s,!1)
if((q.b&1)!==0)return r
return r+q.f0(a,s,c,d)}return q.mP(a,b,c,d)},
nw(a){var s,r=this.b
this.b=0
if(r<=32)return
if(this.a){s=A.aQ(65533)
a.a+=s}else throw A.b(A.ai(A.xK(77),null,null))},
mP(a,b,c,d){var s,r,q,p,o,n,m,l=this,k=65533,j=l.b,i=l.c,h=new A.Z(""),g=b+1,f=a[b]
A:for(s=l.a;;){for(;;g=p){r="AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAFFFFFFFFFFFFFFFFGGGGGGGGGGGGGGGGHHHHHHHHHHHHHHHHHHHHHHHHHHHIHHHJEEBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBKCCCCCCCCCCCCDCLONNNMEEEEEEEEEEE".charCodeAt(f)&31
i=j<=32?f&61694>>>r:(f&63|i<<6)>>>0
j=" \x000:XECCCCCN:lDb \x000:XECCCCCNvlDb \x000:XECCCCCN:lDb AAAAA\x00\x00\x00\x00\x00AAAAA00000AAAAA:::::AAAAAGG000AAAAA00KKKAAAAAG::::AAAAA:IIIIAAAAA000\x800AAAAA\x00\x00\x00\x00 AAAAA".charCodeAt(j+r)
if(j===0){q=A.aQ(i)
h.a+=q
if(g===c)break A
break}else if((j&1)!==0){if(s)switch(j){case 69:case 67:q=A.aQ(k)
h.a+=q
break
case 65:q=A.aQ(k)
h.a+=q;--g
break
default:q=A.aQ(k)
h.a=(h.a+=q)+q
break}else{l.b=j
l.c=g-1
return""}j=0}if(g===c)break A
p=g+1
f=a[g]}p=g+1
f=a[g]
if(f<128){for(;;){if(!(p<c)){o=c
break}n=p+1
f=a[p]
if(f>=128){o=n-1
p=n
break}p=n}if(o-g<20)for(m=g;m<o;++m){q=A.aQ(a[m])
h.a+=q}else{q=A.bH(a,g,o)
h.a+=q}if(o===c)break A
g=p}else g=p}if(d&&j>32)if(s){s=A.aQ(k)
h.a+=s}else{l.b=77
l.c=c
return""}l.b=j
l.c=i
s=h.a
return s.charCodeAt(0)==0?s:s}}
A.kx.prototype={}
A.az.prototype={
by(a){var s,r,q=this,p=q.c
if(p===0)return q
s=!q.a
r=q.b
p=A.bf(p,r)
return new A.az(p===0?!1:s,r,p)},
l8(a){var s,r,q,p,o,n,m,l=this,k=l.c
if(k===0)return $.cg()
s=k-a
if(s<=0)return l.a?$.vY():$.cg()
r=l.b
q=new Uint16Array(s)
for(p=a;p<k;++p)q[p-a]=r[p]
o=l.a
n=A.bf(s,q)
m=new A.az(n===0?!1:o,q,n)
if(o)for(p=0;p<a;++p)if(r[p]!==0)return m.eJ(0,$.kN())
return m},
cK(a,b){var s,r,q,p,o,n,m,l,k,j=this
if(b<0)throw A.b(A.H("shift-amount must be posititve "+b,null))
s=j.c
if(s===0)return j
r=B.b.U(b,16)
q=B.b.aS(b,16)
if(q===0)return j.l8(r)
p=s-r
if(p<=0)return j.a?$.vY():$.cg()
o=j.b
n=new Uint16Array(p)
A.Bk(o,s,b,n)
s=j.a
m=A.bf(p,n)
l=new A.az(m===0?!1:s,n,m)
if(s){if((o[r]&B.b.cJ(1,q)-1)>>>0!==0)return l.eJ(0,$.kN())
for(k=0;k<r;++k)if(o[k]!==0)return l.eJ(0,$.kN())}return l},
a_(a,b){var s,r=this.a
if(r===b.a){s=A.qB(this.b,this.c,b.b,b.c)
return r?0-s:s}return r?-1:1},
eM(a,b){var s,r,q,p=this,o=p.c,n=a.c
if(o<n)return a.eM(p,b)
if(o===0)return $.cg()
if(n===0)return p.a===b?p:p.by(0)
s=o+1
r=new Uint16Array(s)
A.Bf(p.b,o,a.b,n,r)
q=A.bf(s,r)
return new A.az(q===0?!1:b,r,q)},
dF(a,b){var s,r,q,p=this,o=p.c
if(o===0)return $.cg()
s=a.c
if(s===0)return p.a===b?p:p.by(0)
r=new Uint16Array(o)
A.jG(p.b,o,a.b,s,r)
q=A.bf(o,r)
return new A.az(q===0?!1:b,r,q)},
dw(a,b){var s,r,q=this,p=q.c
if(p===0)return b
s=b.c
if(s===0)return q
r=q.a
if(r===b.a)return q.eM(b,r)
if(A.qB(q.b,p,b.b,s)>=0)return q.dF(b,r)
return b.dF(q,!r)},
eJ(a,b){var s,r,q=this,p=q.c
if(p===0)return b.by(0)
s=b.c
if(s===0)return q
r=q.a
if(r!==b.a)return q.eM(b,r)
if(A.qB(q.b,p,b.b,s)>=0)return q.dF(b,r)
return b.dF(q,!r)},
aL(a,b){var s,r,q,p,o,n,m,l=this.c,k=b.c
if(l===0||k===0)return $.cg()
s=l+k
r=this.b
q=b.b
p=new Uint16Array(s)
for(o=0;o<k;){A.xd(q[o],r,0,p,o,l);++o}n=this.a!==b.a
m=A.bf(s,p)
return new A.az(m===0?!1:n,p,m)},
l6(a){var s,r,q,p
if(this.c<a.c)return $.cg()
this.hH(a)
s=$.vh.aV()-$.fZ.aV()
r=A.vj($.vg.aV(),$.fZ.aV(),$.vh.aV(),s)
q=A.bf(s,r)
p=new A.az(!1,r,q)
return this.a!==a.a&&q>0?p.by(0):p},
lW(a){var s,r,q,p=this
if(p.c<a.c)return p
p.hH(a)
s=A.vj($.vg.aV(),0,$.fZ.aV(),$.fZ.aV())
r=A.bf($.fZ.aV(),s)
q=new A.az(!1,s,r)
if($.vi.aV()>0)q=q.cK(0,$.vi.aV())
return p.a&&q.c>0?q.by(0):q},
hH(a){var s,r,q,p,o,n,m,l,k,j,i,h,g,f,e,d,c=this,b=c.c
if(b===$.xa&&a.c===$.xc&&c.b===$.x9&&a.b===$.xb)return
s=a.b
r=a.c
q=16-B.b.giI(s[r-1])
if(q>0){p=new Uint16Array(r+5)
o=A.x8(s,r,q,p)
n=new Uint16Array(b+5)
m=A.x8(c.b,b,q,n)}else{n=A.vj(c.b,0,b,b+2)
o=r
p=s
m=b}l=p[o-1]
k=m-o
j=new Uint16Array(m)
i=A.vk(p,o,k,j)
h=m+1
g=n.$flags|0
if(A.qB(n,m,j,i)>=0){g&2&&A.A(n)
n[m]=1
A.jG(n,h,j,i,n)}else{g&2&&A.A(n)
n[m]=0}f=new Uint16Array(o+2)
f[o]=1
A.jG(f,o+1,p,o,f)
e=m-1
while(k>0){d=A.Bg(l,n,e);--k
A.xd(d,f,0,n,k,o)
if(n[e]<d){i=A.vk(f,o,k,j)
A.jG(n,h,j,i,n)
while(--d,n[e]<d)A.jG(n,h,j,i,n)}--e}$.x9=c.b
$.xa=b
$.xb=s
$.xc=r
$.vg.b=n
$.vh.b=h
$.fZ.b=o
$.vi.b=q},
gv(a){var s,r,q,p=new A.qC(),o=this.c
if(o===0)return 6707
s=this.a?83585:429689
for(r=this.b,q=0;q<o;++q)s=p.$2(s,r[q])
return new A.qD().$1(s)},
D(a,b){if(b==null)return!1
return b instanceof A.az&&this.a_(0,b)===0},
j(a){var s,r,q,p,o,n=this,m=n.c
if(m===0)return"0"
if(m===1){if(n.a)return B.b.j(-n.b[0])
return B.b.j(n.b[0])}s=A.u([],t.s)
m=n.a
r=m?n.by(0):n
while(r.c>1){q=$.vX()
if(q.c===0)A.r(B.aQ)
p=r.lW(q).j(0)
s.push(p)
o=p.length
if(o===1)s.push("000")
if(o===2)s.push("00")
if(o===3)s.push("0")
r=r.l6(q)}s.push(B.b.j(r.b[0]))
if(m)s.push("-")
return new A.d7(s,t.hF).nX(0)},
$ia7:1}
A.qC.prototype={
$2(a,b){a=a+b&536870911
a=a+((a&524287)<<10)&536870911
return a^a>>>6},
$S:171}
A.qD.prototype={
$1(a){a=a+((a&67108863)<<3)&536870911
a^=a>>>11
return a+((a&16383)<<15)&536870911},
$S:66}
A.jR.prototype={
iD(a,b,c){var s=this.a
if(s!=null)if(c!=null)s.register(a,b,c)
else s.register(a,b)},
iT(a){var s=this.a
if(s!=null)s.unregister(a)}}
A.bR.prototype={
D(a,b){var s
if(b==null)return!1
s=!1
if(b instanceof A.bR)if(this.a===b.a)s=this.b===b.b
return s},
gv(a){return A.c_(this.a,this.b,B.d,B.d,B.d,B.d)},
a_(a,b){var s=B.b.a_(this.a,b.a)
if(s!==0)return s
return B.b.a_(this.b,b.b)},
j(a){var s=this,r=A.zM(A.wJ(s)),q=A.ib(A.wH(s)),p=A.ib(A.wE(s)),o=A.ib(A.wF(s)),n=A.ib(A.wG(s)),m=A.ib(A.wI(s)),l=A.wg(A.As(s)),k=s.b,j=k===0?"":A.wg(k)
return r+"-"+q+"-"+p+" "+o+":"+n+":"+m+"."+l+j},
$ia7:1}
A.bS.prototype={
D(a,b){if(b==null)return!1
return b instanceof A.bS&&this.a===b.a},
gv(a){return B.b.gv(this.a)},
a_(a,b){return B.b.a_(this.a,b.a)},
j(a){var s,r,q,p,o,n=this.a,m=B.b.U(n,36e8),l=n%36e8
if(n<0){m=0-m
n=0-l
s="-"}else{n=l
s=""}r=B.b.U(n,6e7)
n%=6e7
q=r<10?"0":""
p=B.b.U(n,1e6)
o=p<10?"0":""
return s+m+":"+q+r+":"+o+p+"."+B.a.oi(B.b.j(n%1e6),6,"0")},
$ia7:1}
A.r8.prototype={
j(a){return this.aE()}}
A.V.prototype={
gbz(){return A.Ar(this)}}
A.hR.prototype={
j(a){var s=this.a
if(s!=null)return"Assertion failed: "+A.ie(s)
return"Assertion failed"}}
A.c3.prototype={}
A.a1.prototype={
gf2(){return"Invalid argument"+(!this.a?"(s)":"")},
gf1(){return""},
j(a){var s=this,r=s.c,q=r==null?"":" ("+r+")",p=s.d,o=p==null?"":": "+A.q(p),n=s.gf2()+q+o
if(!s.a)return n
return n+s.gf1()+": "+A.ie(s.gfQ())},
gfQ(){return this.b}}
A.e0.prototype={
gfQ(){return this.b},
gf2(){return"RangeError"},
gf1(){var s,r=this.e,q=this.f
if(r==null)s=q!=null?": Not less than or equal to "+A.q(q):""
else if(q==null)s=": Not greater than or equal to "+A.q(r)
else if(q>r)s=": Not in inclusive range "+A.q(r)+".."+A.q(q)
else s=q<r?": Valid value range is empty":": Only valid value is "+A.q(r)
return s}}
A.fi.prototype={
gfQ(){return this.b},
gf2(){return"RangeError"},
gf1(){if(this.b<0)return": index must not be negative"
var s=this.f
if(s===0)return": no indices are valid"
return": index should be less than "+s},
gk(a){return this.f}}
A.fO.prototype={
j(a){return"Unsupported operation: "+this.a}}
A.jl.prototype={
j(a){var s=this.a
return s!=null?"UnimplementedError: "+s:"UnimplementedError"}}
A.aU.prototype={
j(a){return"Bad state: "+this.a}}
A.i6.prototype={
j(a){var s=this.a
if(s==null)return"Concurrent modification during iteration."
return"Concurrent modification during iteration: "+A.ie(s)+"."}}
A.iP.prototype={
j(a){return"Out of Memory"},
gbz(){return null},
$iV:1}
A.fF.prototype={
j(a){return"Stack Overflow"},
gbz(){return null},
$iV:1}
A.jQ.prototype={
j(a){return"Exception: "+this.a},
$iJ:1}
A.aS.prototype={
j(a){var s,r,q,p,o,n,m,l,k,j,i,h=this.a,g=""!==h?"FormatException: "+h:"FormatException",f=this.c,e=this.b
if(typeof e=="string"){if(f!=null)s=f<0||f>e.length
else s=!1
if(s)f=null
if(f==null){if(e.length>78)e=B.a.t(e,0,75)+"..."
return g+"\n"+e}for(r=1,q=0,p=!1,o=0;o<f;++o){n=e.charCodeAt(o)
if(n===10){if(q!==o||!p)++r
q=o+1
p=!1}else if(n===13){++r
q=o+1
p=!0}}g=r>1?g+(" (at line "+r+", character "+(f-q+1)+")\n"):g+(" (at character "+(f+1)+")\n")
m=e.length
for(o=f;o<m;++o){n=e.charCodeAt(o)
if(n===10||n===13){m=o
break}}l=""
if(m-q>78){k="..."
if(f-q<75){j=q+75
i=q}else{if(m-f<75){i=m-75
j=m
k=""}else{i=f-36
j=f+36}l="..."}}else{j=m
i=q
k=""}return g+l+B.a.t(e,i,j)+k+"\n"+B.a.aL(" ",f-i+l.length)+"^\n"}else return f!=null?g+(" (at offset "+A.q(f)+")"):g},
$iJ:1,
gjc(){return this.a},
gdD(){return this.b},
ga9(){return this.c}}
A.ir.prototype={
gbz(){return null},
j(a){return"IntegerDivisionByZeroException"},
$iV:1,
$iJ:1}
A.m.prototype={
e5(a,b){return A.i1(this,A.p(this).h("m.E"),b)},
b9(a,b,c){return A.nA(this,b,A.p(this).h("m.E"),c)},
W(a,b){var s
for(s=this.gA(this);s.l();)if(J.z(s.gp(),b))return!0
return!1},
ca(a,b){var s=A.p(this).h("m.E")
if(b)s=A.an(this,s)
else{s=A.an(this,s)
s.$flags=1
s=s}return s},
jt(a){return this.ca(0,!0)},
gk(a){var s,r=this.gA(this)
for(s=0;r.l();)++s
return s},
gE(a){return!this.gA(this).l()},
gaO(a){return!this.gE(this)},
bO(a,b){return A.wY(this,b,A.p(this).h("m.E"))},
aT(a,b){return A.wR(this,b,A.p(this).h("m.E"))},
gah(a){var s=this.gA(this)
if(!s.l())throw A.b(A.bV())
return s.gp()},
X(a,b){var s,r
A.aH(b,"index")
s=this.gA(this)
for(r=b;s.l();){if(r===0)return s.gp();--r}throw A.b(A.ip(b,b-r,this,null,"index"))},
j(a){return A.A5(this,"(",")")}}
A.K.prototype={
j(a){return"MapEntry("+A.q(this.a)+": "+A.q(this.b)+")"}}
A.D.prototype={
gv(a){return A.k.prototype.gv.call(this,0)},
j(a){return"null"}}
A.k.prototype={$ik:1,
D(a,b){return this===b},
gv(a){return A.e_(this)},
j(a){return"Instance of '"+A.iU(this)+"'"},
ga4(a){return A.ue(this)},
toString(){return this.j(this)}}
A.ko.prototype={
j(a){return""},
$iaj:1}
A.Z.prototype={
gk(a){return this.a.length},
ex(a){var s=A.q(a)
this.a+=s},
a5(a){var s=A.aQ(a)
this.a+=s},
j(a){var s=this.a
return s.charCodeAt(0)==0?s:s}}
A.pt.prototype={
$2(a,b){throw A.b(A.ai("Illegal IPv6 address, "+a,this.a,b))},
$S:78}
A.hz.prototype={
gim(){var s,r,q,p,o=this,n=o.w
if(n===$){s=o.a
r=s.length!==0?s+":":""
q=o.c
p=q==null
if(!p||s==="file"){s=r+"//"
r=o.b
if(r.length!==0)s=s+r+"@"
if(!p)s+=q
r=o.d
if(r!=null)s=s+":"+A.q(r)}else s=r
s+=o.e
r=o.f
if(r!=null)s=s+"?"+r
r=o.r
if(r!=null)s=s+"#"+r
n=o.w=s.charCodeAt(0)==0?s:s}return n},
gol(){var s,r,q=this,p=q.x
if(p===$){s=q.e
if(s.length!==0&&s.charCodeAt(0)===47)s=B.a.a0(s,1)
r=s.length===0?B.J:A.nv(new A.a8(A.u(s.split("/"),t.s),A.Du(),t.iZ),t.N)
q.x!==$&&A.vT()
p=q.x=r}return p},
gv(a){var s,r=this,q=r.y
if(q===$){s=B.a.gv(r.gim())
r.y!==$&&A.vT()
r.y=s
q=s}return q},
gh5(){return this.b},
gbI(){var s=this.c
if(s==null)return""
if(B.a.K(s,"[")&&!B.a.S(s,"v",1))return B.a.t(s,1,s.length-1)
return s},
gdk(){var s=this.d
return s==null?A.xy(this.a):s},
gdm(){var s=this.f
return s==null?"":s},
gec(){var s=this.r
return s==null?"":s},
ef(a){var s=this.a
if(a.length!==s.length)return!1
return A.xQ(a,s,0)>=0},
jq(a){var s,r,q,p,o,n,m,l,k=this,j=k.a
if(a!=null){a=A.vs(a,0,a.length)
s=a!==j}else{a=j
s=!1}r=a==="file"
q=k.b
p=k.d
if(s)p=A.tn(p,a)
o=k.c
if(!(o!=null))o=q.length!==0||p!=null||r?"":null
n=k.e
if(!r)m=o!=null&&n.length!==0
else m=!0
if(m&&!B.a.K(n,"/"))n="/"+n
l=n
return A.hA(a,q,o,p,l,k.f,k.r)},
i_(a,b){var s,r,q,p,o,n,m
for(s=0,r=0;B.a.S(b,"../",r);){r+=3;++s}q=B.a.cz(a,"/")
for(;;){if(!(q>0&&s>0))break
p=B.a.eg(a,"/",q-1)
if(p<0)break
o=q-p
n=o!==2
m=!1
if(!n||o===3)if(a.charCodeAt(p+1)===46)n=!n||a.charCodeAt(p+2)===46
else n=m
else n=m
if(n)break;--s
q=p}return B.a.c9(a,q+1,null,B.a.a0(b,r-3*s))},
dq(a){return this.dr(A.df(a))},
dr(a){var s,r,q,p,o,n,m,l,k,j,i,h=this
if(a.gao().length!==0)return a
else{s=h.a
if(a.gfK()){r=a.jq(s)
return r}else{q=h.b
p=h.c
o=h.d
n=h.e
if(a.gj5())m=a.gee()?a.gdm():h.f
else{l=A.C6(h,n)
if(l>0){k=B.a.t(n,0,l)
n=a.gfJ()?k+A.dv(a.gaQ()):k+A.dv(h.i_(B.a.a0(n,k.length),a.gaQ()))}else if(a.gfJ())n=A.dv(a.gaQ())
else if(n.length===0)if(p==null)n=s.length===0?a.gaQ():A.dv(a.gaQ())
else n=A.dv("/"+a.gaQ())
else{j=h.i_(n,a.gaQ())
r=s.length===0
if(!r||p!=null||B.a.K(n,"/"))n=A.dv(j)
else n=A.vu(j,!r||p!=null)}m=a.gee()?a.gdm():null}}}i=a.gfL()?a.gec():null
return A.hA(s,q,p,o,n,m,i)},
gfK(){return this.c!=null},
gee(){return this.f!=null},
gfL(){return this.r!=null},
gj5(){return this.e.length===0},
gfJ(){return B.a.K(this.e,"/")},
h3(){var s,r=this,q=r.a
if(q!==""&&q!=="file")throw A.b(A.Q("Cannot extract a file path from a "+q+" URI"))
q=r.f
if((q==null?"":q)!=="")throw A.b(A.Q(u.z))
q=r.r
if((q==null?"":q)!=="")throw A.b(A.Q(u.A))
if(r.c!=null&&r.gbI()!=="")A.r(A.Q(u.Q))
s=r.gol()
A.C1(s,!1)
q=A.v8(B.a.K(r.e,"/")?"/":"",s,"/")
q=q.charCodeAt(0)==0?q:q
return q},
j(a){return this.gim()},
D(a,b){var s,r,q,p=this
if(b==null)return!1
if(p===b)return!0
s=!1
if(t.R.b(b))if(p.a===b.gao())if(p.c!=null===b.gfK())if(p.b===b.gh5())if(p.gbI()===b.gbI())if(p.gdk()===b.gdk())if(p.e===b.gaQ()){r=p.f
q=r==null
if(!q===b.gee()){if(q)r=""
if(r===b.gdm()){r=p.r
q=r==null
if(!q===b.gfL()){s=q?"":r
s=s===b.gec()}}}}return s},
$ijr:1,
gao(){return this.a},
gaQ(){return this.e}}
A.ps.prototype={
gju(){var s,r,q,p,o=this,n=null,m=o.c
if(m==null){m=o.a
s=o.b[0]+1
r=B.a.bn(m,"?",s)
q=m.length
if(r>=0){p=A.hB(m,r+1,q,256,!1,!1)
q=r}else p=n
m=o.c=new A.jN("data","",n,n,A.hB(m,s,q,128,!1,!1),p,n)}return m},
j(a){var s=this.a
return this.b[0]===-1?"data:"+s:s}}
A.bh.prototype={
gfK(){return this.c>0},
gfM(){return this.c>0&&this.d+1<this.e},
gee(){return this.f<this.r},
gfL(){return this.r<this.a.length},
gfJ(){return B.a.S(this.a,"/",this.e)},
gj5(){return this.e===this.f},
ef(a){var s=a.length
if(s===0)return this.b<0
if(s!==this.b)return!1
return A.xQ(a,this.a,0)>=0},
gao(){var s=this.w
return s==null?this.w=this.l1():s},
l1(){var s,r=this,q=r.b
if(q<=0)return""
s=q===4
if(s&&B.a.K(r.a,"http"))return"http"
if(q===5&&B.a.K(r.a,"https"))return"https"
if(s&&B.a.K(r.a,"file"))return"file"
if(q===7&&B.a.K(r.a,"package"))return"package"
return B.a.t(r.a,0,q)},
gh5(){var s=this.c,r=this.b+3
return s>r?B.a.t(this.a,r,s-1):""},
gbI(){var s=this.c
return s>0?B.a.t(this.a,s,this.d):""},
gdk(){var s,r=this
if(r.gfM())return A.ym(B.a.t(r.a,r.d+1,r.e))
s=r.b
if(s===4&&B.a.K(r.a,"http"))return 80
if(s===5&&B.a.K(r.a,"https"))return 443
return 0},
gaQ(){return B.a.t(this.a,this.e,this.f)},
gdm(){var s=this.f,r=this.r
return s<r?B.a.t(this.a,s+1,r):""},
gec(){var s=this.r,r=this.a
return s<r.length?B.a.a0(r,s+1):""},
hW(a){var s=this.d+1
return s+a.length===this.e&&B.a.S(this.a,a,s)},
ot(){var s=this,r=s.r,q=s.a
if(r>=q.length)return s
return new A.bh(B.a.t(q,0,r),s.b,s.c,s.d,s.e,s.f,r,s.w)},
jq(a){var s,r,q,p,o,n,m,l,k,j,i,h=this,g=null
if(a!=null){a=A.vs(a,0,a.length)
s=!(h.b===a.length&&B.a.K(h.a,a))}else{a=h.gao()
s=!1}r=a==="file"
q=h.c
p=q>0?B.a.t(h.a,h.b+3,q):""
o=h.gfM()?h.gdk():g
if(s)o=A.tn(o,a)
q=h.c
if(q>0)n=B.a.t(h.a,q,h.d)
else n=p.length!==0||o!=null||r?"":g
q=h.a
m=h.f
l=B.a.t(q,h.e,m)
if(!r)k=n!=null&&l.length!==0
else k=!0
if(k&&!B.a.K(l,"/"))l="/"+l
k=h.r
j=m<k?B.a.t(q,m+1,k):g
m=h.r
i=m<q.length?B.a.a0(q,m+1):g
return A.hA(a,p,n,o,l,j,i)},
dq(a){return this.dr(A.df(a))},
dr(a){if(a instanceof A.bh)return this.mc(this,a)
return this.ip().dr(a)},
mc(a,b){var s,r,q,p,o,n,m,l,k,j,i,h,g,f,e,d,c=b.b
if(c>0)return b
s=b.c
if(s>0){r=a.b
if(r<=0)return b
q=r===4
if(q&&B.a.K(a.a,"file"))p=b.e!==b.f
else if(q&&B.a.K(a.a,"http"))p=!b.hW("80")
else p=!(r===5&&B.a.K(a.a,"https"))||!b.hW("443")
if(p){o=r+1
return new A.bh(B.a.t(a.a,0,o)+B.a.a0(b.a,c+1),r,s+o,b.d+o,b.e+o,b.f+o,b.r+o,a.w)}else return this.ip().dr(b)}n=b.e
c=b.f
if(n===c){s=b.r
if(c<s){r=a.f
o=r-c
return new A.bh(B.a.t(a.a,0,r)+B.a.a0(b.a,c),a.b,a.c,a.d,a.e,c+o,s+o,a.w)}c=b.a
if(s<c.length){r=a.r
return new A.bh(B.a.t(a.a,0,r)+B.a.a0(c,s),a.b,a.c,a.d,a.e,a.f,s+(r-s),a.w)}return a.ot()}s=b.a
if(B.a.S(s,"/",n)){m=a.e
l=A.xq(this)
k=l>0?l:m
o=k-n
return new A.bh(B.a.t(a.a,0,k)+B.a.a0(s,n),a.b,a.c,a.d,m,c+o,b.r+o,a.w)}j=a.e
i=a.f
if(j===i&&a.c>0){while(B.a.S(s,"../",n))n+=3
o=j-n+1
return new A.bh(B.a.t(a.a,0,j)+"/"+B.a.a0(s,n),a.b,a.c,a.d,j,c+o,b.r+o,a.w)}h=a.a
l=A.xq(this)
if(l>=0)g=l
else for(g=j;B.a.S(h,"../",g);)g+=3
f=0
for(;;){e=n+3
if(!(e<=c&&B.a.S(s,"../",n)))break;++f
n=e}for(d="";i>g;){--i
if(h.charCodeAt(i)===47){if(f===0){d="/"
break}--f
d="/"}}if(i===g&&a.b<=0&&!B.a.S(h,"/",j)){n-=f*3
d=""}o=i-n+d.length
return new A.bh(B.a.t(h,0,i)+d+B.a.a0(s,n),a.b,a.c,a.d,j,c+o,b.r+o,a.w)},
h3(){var s,r=this,q=r.b
if(q>=0){s=!(q===4&&B.a.K(r.a,"file"))
q=s}else q=!1
if(q)throw A.b(A.Q("Cannot extract a file path from a "+r.gao()+" URI"))
q=r.f
s=r.a
if(q<s.length){if(q<r.r)throw A.b(A.Q(u.z))
throw A.b(A.Q(u.A))}if(r.c<r.d)A.r(A.Q(u.Q))
q=B.a.t(s,r.e,q)
return q},
gv(a){var s=this.x
return s==null?this.x=B.a.gv(this.a):s},
D(a,b){if(b==null)return!1
if(this===b)return!0
return t.R.b(b)&&this.a===b.j(0)},
ip(){var s=this,r=null,q=s.gao(),p=s.gh5(),o=s.c>0?s.gbI():r,n=s.gfM()?s.gdk():r,m=s.a,l=s.f,k=B.a.t(m,s.e,l),j=s.r
l=l<j?s.gdm():r
return A.hA(q,p,o,n,k,l,j<m.length?s.gec():r)},
j(a){return this.a},
$ijr:1}
A.jN.prototype={}
A.ii.prototype={
i(a,b){var s=!0
s=typeof b=="string"
if(s)A.wj(b)
return this.a.get(b)},
j(a){return"Expando:null"}}
A.tM.prototype={
$0(){var s=v.G.performance
if(t.m.b(s))if(s.measure!=null&&s.mark!=null&&s.clearMeasures!=null&&s.clearMarks!=null)return s
return null},
$S:79}
A.tK.prototype={
$0(){var s=v.G.JSON
if(t.m.b(s))return s
throw A.b(A.Q("Missing JSON.parse() support"))},
$S:20}
A.vf.prototype={}
A.iN.prototype={
j(a){return"Promise was rejected with a value of `"+(this.a?"undefined":"null")+"`."},
$iJ:1}
A.mK.prototype={
$2(a,b){this.a.bb(new A.mI(a),new A.mJ(b),t.X)},
$S:91}
A.mI.prototype={
$1(a){var s=this.a
return s.call(s)},
$S:96}
A.mJ.prototype={
$2(a,b){var s=A.Cn(a,b),r=this.a
r.call(r,s)
return s},
$S:98}
A.uk.prototype={
$1(a){var s,r,q,p
if(A.y_(a))return a
s=this.a
if(s.F(a))return s.i(0,a)
if(t.av.b(a)){r={}
s.m(0,a,r)
for(s=J.a0(a.ga3());s.l();){q=s.gp()
r[q]=this.$1(a.i(0,q))}return r}else if(t.e7.b(a)){p=[]
s.m(0,a,p)
B.c.a7(p,J.dE(a,this,t.z))
return p}else return a},
$S:100}
A.uB.prototype={
$1(a){return this.a.V(a)},
$S:13}
A.uC.prototype={
$1(a){if(a==null)return this.a.ac(new A.iN(a===undefined))
return this.a.ac(a)},
$S:13}
A.rG.prototype={
ek(a){if(a<=0||a>4294967296)throw A.b(A.ay(u.E+a))
return Math.random()*a>>>0}}
A.rH.prototype={
kK(){var s=self.crypto
if(s!=null)if(s.getRandomValues!=null)return
throw A.b(A.Q("No source of cryptographically secure random numbers available."))},
ek(a){var s,r,q,p,o,n,m,l
if(a<=0||a>4294967296)throw A.b(A.ay(u.E+a))
if(a>255)if(a>65535)s=a>16777215?4:3
else s=2
else s=1
r=this.a
r.$flags&2&&A.A(r,11)
r.setUint32(0,0,!1)
q=4-s
p=A.O(Math.pow(256,s))
for(o=a-1,n=(a&o)===0;;){crypto.getRandomValues(J.cL(B.af.gau(r),q,s))
m=r.getUint32(0,!1)
if(n)return(m&o)>>>0
l=m%a
if(m-l+a<p)return l}}}
A.id.prototype={
giB(){return this},
gv(a){return(J.U(this.a)^A.e_(this.b)^492929599)>>>0},
D(a,b){if(b==null)return!1
return b instanceof A.id&&J.z(this.a,b.a)&&this.b===b.b}}
A.fS.prototype={
giB(){return null},
gv(a){return B.aa.gv(this.a)^842997089},
D(a,b){if(b==null)return!1
return b instanceof A.fS}}
A.fG.prototype={
q(a,b){var s,r=this
if(r.b)throw A.b(A.C("Can't add a Stream to a closed StreamGroup."))
s=r.c
if(s===B.aG)r.e.cC(b,new A.os())
else if(s===B.aF)return b.O(null).u()
else r.e.cC(b,new A.ot(r,b))
return null},
lK(){var s,r,q,p,o,n,m,l=this
l.c=B.aH
r=l.e
q=A.an(new A.aF(r,A.p(r).h("aF<1,2>")),l.$ti.h("K<B<1>,ac<1>?>"))
p=q.length
o=0
for(;o<q.length;q.length===p||(0,A.a6)(q),++o){n=q[o]
if(n.b!=null)continue
s=n.a
try{r.m(0,s,l.hY(s))}catch(m){r=l.ik()
if(r!=null)r.iK(new A.or())
throw m}}},
mh(){this.c=B.aI
for(var s=this.e,s=new A.b0(s,s.r,s.e);s.l();)s.d.ai()},
mj(){this.c=B.aH
for(var s=this.e,s=new A.b0(s,s.r,s.e);s.l();)s.d.am()},
ik(){var s,r,q,p
this.c=B.aF
s=this.e
r=A.p(s).h("aF<1,2>")
q=t.bC
p=A.an(new A.fy(A.nA(new A.aF(s,r),new A.oq(this),r.h("m.E"),t.m2),q),q.h("m.E"))
s.aF(0)
return p.length===0?null:A.mO(p,t.H)},
hY(a){var s,r=this.a
r===$&&A.T()
s=a.az(r.gc4(r),new A.op(this,a),r.gfu())
if(this.c===B.aI)s.ai()
return s}}
A.os.prototype={
$0(){return null},
$S:1}
A.ot.prototype={
$0(){return this.a.hY(this.b)},
$S(){return this.a.$ti.h("ac<1>()")}}
A.or.prototype={
$1(a){},
$S:10}
A.oq.prototype={
$1(a){var s,r,q=a.b
try{if(q!=null){s=q.u()
return s}s=a.a.O(null).u()
return s}catch(r){return null}},
$S(){return this.a.$ti.h("n<~>?(K<B<1>,ac<1>?>)")}}
A.op.prototype={
$0(){var s=this.a,r=s.e,q=r.H(0,this.b),p=q==null?null:q.u()
if(r.a===0)if(s.b){s=s.a
s===$&&A.T()
A.kJ(s.gaG())}return p},
$S:0}
A.eC.prototype={
j(a){return this.a}}
A.R.prototype={
i(a,b){var s,r=this
if(!r.ff(b))return null
s=r.c.i(0,r.a.$1(r.$ti.h("R.K").a(b)))
return s==null?null:s.b},
m(a,b,c){var s=this
if(!s.ff(b))return
s.c.m(0,s.a.$1(b),new A.K(b,c,s.$ti.h("K<R.K,R.V>")))},
a7(a,b){b.ad(0,new A.lp(this))},
bl(a,b,c){return this.c.bl(0,b,c)},
F(a){var s=this
if(!s.ff(a))return!1
return s.c.F(s.a.$1(s.$ti.h("R.K").a(a)))},
gbm(){var s=this.c,r=A.p(s).h("aF<1,2>")
return A.nA(new A.aF(s,r),new A.lq(this),r.h("m.E"),this.$ti.h("K<R.K,R.V>"))},
ad(a,b){this.c.ad(0,new A.lr(this,b))},
gE(a){return this.c.a===0},
ga3(){var s=this.c,r=A.p(s).h("bW<2>")
return A.nA(new A.bW(s,r),new A.ls(this),r.h("m.E"),this.$ti.h("R.K"))},
gk(a){return this.c.a},
cA(a,b,c,d){return this.c.cA(0,new A.lt(this,b,c,d),c,d)},
j(a){return A.ny(this)},
ff(a){return this.$ti.h("R.K").b(a)},
$ia3:1}
A.lp.prototype={
$2(a,b){this.a.m(0,a,b)
return b},
$S(){return this.a.$ti.h("~(R.K,R.V)")}}
A.lq.prototype={
$1(a){var s=a.b
return new A.K(s.a,s.b,this.a.$ti.h("K<R.K,R.V>"))},
$S(){return this.a.$ti.h("K<R.K,R.V>(K<R.C,K<R.K,R.V>>)")}}
A.lr.prototype={
$2(a,b){return this.b.$2(b.a,b.b)},
$S(){return this.a.$ti.h("~(R.C,K<R.K,R.V>)")}}
A.ls.prototype={
$1(a){return a.a},
$S(){return this.a.$ti.h("R.K(K<R.K,R.V>)")}}
A.lt.prototype={
$2(a,b){return this.b.$2(b.a,b.b)},
$S(){return this.a.$ti.I(this.c).I(this.d).h("K<1,2>(R.C,K<R.K,R.V>)")}}
A.f7.prototype={
bH(a,b){return J.z(a,b)},
fN(a){return J.U(a)},
nW(a){return!0}}
A.eF.prototype={
bH(a,b){var s,r,q,p,o
if(a===b)return!0
s=A.uU(B.C.gnk(),B.C.gnP(),B.C.gnV(),this.$ti.h("eF.E"),t.S)
for(r=a.gA(a),q=0;r.l();){p=r.gp()
o=s.i(0,p)
s.m(0,p,(o==null?0:o)+1);++q}for(r=b.gA(b);r.l();){p=r.gp()
o=s.i(0,p)
if(o==null||o===0)return!1
s.m(0,p,o-1);--q}return q===0}}
A.d8.prototype={}
A.ex.prototype={
gv(a){return 3*J.U(this.b)+7*J.U(this.c)&2147483647},
D(a,b){if(b==null)return!1
return b instanceof A.ex&&J.z(this.b,b.b)&&J.z(this.c,b.c)}}
A.iE.prototype={
bH(a,b){var s,r,q,p,o
if(a==b)return!0
if(a==null||b==null)return!1
if(a.gk(a)!==b.gk(b))return!1
s=A.uU(null,null,null,t.fA,t.S)
for(r=J.a0(a.ga3());r.l();){q=r.gp()
p=new A.ex(this,q,a.i(0,q))
o=s.i(0,p)
s.m(0,p,(o==null?0:o)+1)}for(r=J.a0(b.ga3());r.l();){q=r.gp()
p=new A.ex(this,q,b.i(0,q))
o=s.i(0,p)
if(o==null||o===0)return!1
s.m(0,p,o-1)}return!0},
fN(a){var s,r,q,p,o,n
if(a==null)return B.aa.gv(null)
for(s=J.a0(a.ga3()),r=this.$ti.y[1],q=0;s.l();){p=s.gp()
o=J.U(p)
n=a.i(0,p)
q=q+3*o+7*J.U(n==null?r.a(n):n)&2147483647}q=q+(q<<3>>>0)&2147483647
q^=q>>>11
return q+(q<<15>>>0)&2147483647}}
A.iL.prototype={
sk(a,b){A.wA()},
q(a,b){return A.wA()}}
A.jo.prototype={}
A.kV.prototype={}
A.ct.prototype={}
A.hV.prototype={
n(){},
$ilA:1}
A.hW.prototype={
ns(){if(this.w)throw A.b(A.C("Can't finalize a finalized Request."))
this.w=!0
return B.aK},
j(a){return this.a+" "+this.b.j(0)}}
A.l7.prototype={
$2(a,b){return a.toLowerCase()===b.toLowerCase()},
$S:109}
A.l8.prototype={
$1(a){return B.a.gv(a.toLowerCase())},
$S:111}
A.l9.prototype={
eL(a,b,c,d,e,f,g){var s=this.b
if(s<100)throw A.b(A.H("Invalid status code "+s+".",null))
else{s=this.d
if(s!=null&&s<0)throw A.b(A.H("Invalid content length "+A.q(s)+".",null))}}}
A.i_.prototype={
ap(a){return this.kc(a)},
kc(b6){var s=0,r=A.i(t.n),q,p=2,o=[],n=[],m=this,l,k,j,i,h,g,f,e,d,c,b,a,a0,a1,a2,a3,a4,a5,a6,a7,a8,a9,b0,b1,b2,b3,b4,b5
var $async$ap=A.d(function(b7,b8){if(b7===1){o.push(b8)
s=p}for(;;)switch(s){case 0:if(m.b)throw A.b(A.wd("HTTP request failed. Client is already closed.",b6.b))
a4=v.G
l=new a4.AbortController()
a5=m.c
a5.push(l)
b6.hi()
s=3
return A.a(new A.cN(A.wS(b6.y,t.f4)).h2(),$async$ap)
case 3:k=b8
p=5
j=b6
i=null
h=!1
g=null
if(j instanceof A.hM){if(h)a6=i
else{h=!0
a7=j.cx
i=a7
a6=a7}a6=a6!=null}else a6=!1
if(a6){if(h){a6=i
a8=a6}else{h=!0
a7=j.cx
i=a7
a8=a7}g=a8==null?t.p8.a(a8):a8
g.J(new A.ld(l))}a6=b6.b
a9=a6.j(0)
b0=!J.kR(k)?k:null
b1=t.N
f=A.S(b1,t.K)
e=b6.y.length
d=null
if(e!=null){d=e
J.kP(f,"content-length",d)}for(b2=b6.r,b2=new A.aF(b2,A.p(b2).h("aF<1,2>")).gA(0);b2.l();){b3=b2.d
b3.toString
c=b3
J.kP(f,c.a,c.b)}f=A.DT(f)
f.toString
A.P(f)
b2=l.signal
s=8
return A.a(A.aq(a4.fetch(a9,{method:b6.a,headers:f,body:b0,credentials:"same-origin",redirect:"follow",signal:b2}),t.m),$async$ap)
case 8:b=b8
a=b.headers.get("content-length")
a0=a!=null?A.v4(a,null):null
if(a0==null&&a!=null){f=A.wd("Invalid content-length header ["+a+"].",a6)
throw A.b(f)}a1=A.S(b1,b1)
b.headers.forEach(A.kB(new A.le(a1)))
f=A.Cd(b6,b)
a4=b.status
a6=a1
b0=a0
A.df(b.url)
b1=b.statusText
f=new A.jf(A.yA(f),b6,a4,b1,b0,a6,!1,!0)
f.eL(a4,b0,a6,!1,!0,b1,b6)
q=f
n=[1]
s=6
break
n.push(7)
s=6
break
case 5:p=4
b5=o.pop()
a2=A.E(b5)
a3=A.M(b5)
A.y4(a2,a3,b6)
n.push(7)
s=6
break
case 4:n=[2]
case 6:p=2
B.c.H(a5,l)
s=n.pop()
break
case 7:case 1:return A.f(q,r)
case 2:return A.e(o.at(-1),r)}})
return A.h($async$ap,r)},
n(){var s,r,q
for(s=this.c,r=s.length,q=0;q<s.length;s.length===r||(0,A.a6)(s),++q)s[q].abort()
this.b=!0}}
A.ld.prototype={
$0(){return this.a.abort()},
$S:0}
A.le.prototype={
$3(a,b,c){this.a.m(0,b.toLowerCase(),a)},
$2(a,b){return this.$3(a,b,null)},
$S:115}
A.tA.prototype={
$1(a){return A.eN(this.a,this.b,a)},
$S:116}
A.tN.prototype={
$0(){var s=this.a,r=s.a
if(r!=null){s.a=null
r.L()}},
$S:0}
A.tO.prototype={
$0(){var s=0,r=A.i(t.H),q=1,p=[],o=this,n,m,l,k
var $async$$0=A.d(function(a,b){if(a===1){p.push(b)
s=q}for(;;)switch(s){case 0:q=3
o.a.c=!0
s=6
return A.a(A.aq(o.b.cancel(),t.X),$async$$0)
case 6:q=1
s=5
break
case 3:q=2
k=p.pop()
n=A.E(k)
m=A.M(k)
if(!o.a.b)A.y4(n,m,o.c)
s=5
break
case 2:s=1
break
case 5:return A.f(null,r)
case 1:return A.e(p.at(-1),r)}})
return A.h($async$$0,r)},
$S:3}
A.cN.prototype={
h2(){var s=new A.l($.o,t.jz),r=new A.a9(s,t.iq),q=new A.jK(new A.lo(r),new Uint8Array(1024))
this.B(q.gc4(q),!0,q.gaG(),r.gmJ())
return s}}
A.lo.prototype={
$1(a){return this.a.V(new Uint8Array(A.vB(a)))},
$S:121}
A.bP.prototype={
j(a){var s=this.b,r="ClientException: "+this.a
if(s!=null)return r+", uri="+s.j(0)
else return r},
$iJ:1}
A.o8.prototype={
gfF(){var s,r
if(this.gbC()==null||!this.gbC().c.a.F("charset"))return B.l
s=this.gbC().c.a.i(0,"charset")
s.toString
r=A.wh(s)
return r==null?A.r(A.ai('Unsupported encoding "'+s+'".',null,null)):r},
siJ(a){var s,r,q,p,o,n,m=this,l=m.gfF().b8(a)
m.kV()
m.y=A.yB(l)
s=m.gbC()
if(s==null){l=t.N
m.sbC(A.nB("text","plain",A.bC(["charset",m.gfF().gbL()],l,l)))}else{l=m.gbC()
if(l!=null){r=l.a
if(r!=="text"){l=r+"/"+l.b
l=l==="application/xml"||l==="application/xml-external-parsed-entity"||l==="application/xml-dtd"||B.a.bG(l,"+xml")}else l=!0}else l=!1
if(l&&!s.c.a.F("charset")){l=t.N
q=A.bC(["charset",m.gfF().gbL()],l,l)
p=s.a
o=s.b
n=A.wv(s.c,l,l)
n.a7(0,q)
m.sbC(A.nB(p,o,n))}}},
gbC(){var s=this.r.i(0,"content-type")
if(s==null)return null
return A.wz(s)},
sbC(a){this.r.m(0,"content-type",a.j(0))},
kV(){if(!this.w)return
throw A.b(A.C("Can't modify a finalized Request."))}}
A.hM.prototype={}
A.jA.prototype={}
A.e2.prototype={}
A.cw.prototype={}
A.jf.prototype={}
A.eY.prototype={}
A.fs.prototype={
j(a){var s=new A.Z(""),r=this.a
s.a=r
r+="/"
s.a=r
s.a=r+this.b
this.c.a.ad(0,new A.nE(s))
r=s.a
return r.charCodeAt(0)==0?r:r}}
A.nC.prototype={
$0(){var s,r,q,p,o,n,m,l,k,j=this.a,i=new A.oT(null,j),h=$.ze()
i.eH(h)
s=$.zd()
i.d6(s)
r=i.gfS().i(0,0)
r.toString
i.d6("/")
i.d6(s)
q=i.gfS().i(0,0)
q.toString
i.eH(h)
p=t.N
o=A.S(p,p)
for(;;){p=i.d=B.a.cB(";",j,i.c)
n=i.e=i.c
m=p!=null
p=m?i.e=i.c=p.gC():n
if(!m)break
p=i.d=h.cB(0,j,p)
i.e=i.c
if(p!=null)i.e=i.c=p.gC()
i.d6(s)
if(i.c!==i.e)i.d=null
p=i.d.i(0,0)
p.toString
i.d6("=")
n=i.d=s.cB(0,j,i.c)
l=i.e=i.c
m=n!=null
if(m){n=i.e=i.c=n.gC()
l=n}else n=l
if(m){if(n!==l)i.d=null
n=i.d.i(0,0)
n.toString
k=n}else k=A.DB(i)
n=i.d=h.cB(0,j,i.c)
i.e=i.c
if(n!=null)i.e=i.c=n.gC()
o.m(0,p,k)}i.np()
return A.nB(r,q,o)},
$S:123}
A.nE.prototype={
$2(a,b){var s,r,q=this.a
q.a+="; "+a+"="
s=$.zb()
s=s.b.test(b)
r=q.a
if(s){q.a=r+'"'
s=A.yx(b,$.z_(),new A.nD(),null)
q.a=(q.a+=s)+'"'}else q.a=r+b},
$S:33}
A.nD.prototype={
$1(a){return"\\"+A.q(a.i(0,0))},
$S:23}
A.u8.prototype={
$1(a){var s=a.i(0,1)
s.toString
return s},
$S:23}
A.co.prototype={
D(a,b){if(b==null)return!1
return b instanceof A.co&&this.b===b.b},
a_(a,b){return this.b-b.b},
gv(a){return this.b},
j(a){return this.a},
$ia7:1}
A.dT.prototype={
j(a){return"["+this.a.a+"] "+this.d+": "+this.b}}
A.dU.prototype={
gj_(){var s=this.b,r=s==null?null:s.a.length!==0,q=this.a
return r===!0?s.gj_()+"."+q:q},
gnZ(){var s,r
if(this.b==null){s=this.c
s.toString
r=s}else{s=$.uL().c
s.toString
r=s}return r},
P(a,b,c,d){var s,r,q=this,p=a.b
if(p>=q.gnZ().b){if((d==null||d===B.t)&&p>=2000){d=A.e7()
if(c==null)c="autogenerated stack trace for "+a.j(0)+" "+b}p=q.gj_()
s=Date.now()
$.ww=$.ww+1
r=new A.dT(a,b,p,new A.bR(s,0,!1),c,d)
if(q.b==null)q.i5(r)
else $.uL().i5(r)}},
o7(a,b){return this.P(a,b,null,null)},
f5(){if(this.b==null){var s=this.f
if(s==null)s=this.f=A.c2(!0,t.ag)
return new A.ao(s,A.p(s).h("ao<1>"))}else return $.uL().f5()},
i5(a){var s=this.f
return s==null?null:s.q(0,a)}}
A.nw.prototype={
$0(){var s,r,q=this.a
if(B.a.K(q,"."))A.r(A.H("name shouldn't start with a '.'",null))
if(B.a.bG(q,"."))A.r(A.H("name shouldn't end with a '.'",null))
s=B.a.cz(q,".")
if(s===-1)r=q!==""?A.v3(""):null
else{r=A.v3(B.a.t(q,0,s))
q=B.a.a0(q,s+1)}return A.wx(q,r,A.S(t.N,t.W))},
$S:136}
A.lR.prototype={
mx(a){var s,r,q=t.mf
A.yb("absolute",A.u([a,null,null,null,null,null,null,null,null,null,null,null,null,null,null],q))
s=this.a
s=s.aA(a)>0&&!s.bJ(a)
if(s)return a
s=A.yi()
r=A.u([s,a,null,null,null,null,null,null,null,null,null,null,null,null,null,null],q)
A.yb("join",r)
return this.nY(new A.fU(r,t.lS))},
nY(a){var s,r,q,p,o,n,m,l,k
for(s=a.gA(0),r=new A.eg(s,new A.lS()),q=this.a,p=!1,o=!1,n="";r.l();){m=s.gp()
if(q.bJ(m)&&o){l=A.iQ(m,q)
k=n.charCodeAt(0)==0?n:n
n=B.a.t(k,0,q.cE(k,!0))
l.b=n
if(q.di(n))l.e[0]=q.gcf()
n=l.j(0)}else if(q.aA(m)>0){o=!q.bJ(m)
n=m}else{if(!(m.length!==0&&q.fB(m[0])))if(p)n+=q.gcf()
n+=m}p=q.di(m)}return n.charCodeAt(0)==0?n:n},
dE(a,b){var s=A.iQ(b,this.a),r=s.d,q=A.a5(r).h("c6<1>")
r=A.an(new A.c6(r,new A.lT(),q),q.h("m.E"))
s.d=r
q=s.b
if(q!=null)B.c.nU(r,0,q)
return s.d},
fW(a){var s
if(!this.lB(a))return a
s=A.iQ(a,this.a)
s.fV()
return s.j(0)},
lB(a){var s,r,q,p,o,n,m,l=this.a,k=l.aA(a)
if(k!==0){if(l===$.kM())for(s=0;s<k;++s)if(a.charCodeAt(s)===47)return!0
r=k
q=47}else{r=0
q=null}for(p=a.length,s=r,o=null;s<p;++s,o=q,q=n){n=a.charCodeAt(s)
if(l.bo(n)){if(l===$.kM()&&n===47)return!0
if(q!=null&&l.bo(q))return!0
if(q===46)m=o==null||o===46||l.bo(o)
else m=!1
if(m)return!0}}if(q==null)return!0
if(l.bo(q))return!0
if(q===46)l=o==null||l.bo(o)||o===46
else l=!1
if(l)return!0
return!1},
os(a){var s,r,q,p,o=this,n='Unable to find a path to "',m=o.a,l=m.aA(a)
if(l<=0)return o.fW(a)
s=A.yi()
if(m.aA(s)<=0&&m.aA(a)>0)return o.fW(a)
if(m.aA(a)<=0||m.bJ(a))a=o.mx(a)
if(m.aA(a)<=0&&m.aA(s)>0)throw A.b(A.wB(n+a+'" from "'+s+'".'))
r=A.iQ(s,m)
r.fV()
q=A.iQ(a,m)
q.fV()
l=r.d
if(l.length!==0&&l[0]===".")return q.j(0)
l=r.b
p=q.b
if(l!=p)l=l==null||p==null||!m.fZ(l,p)
else l=!1
if(l)return q.j(0)
for(;;){l=r.d
if(l.length!==0){p=q.d
l=p.length!==0&&m.fZ(l[0],p[0])}else l=!1
if(!l)break
B.c.ep(r.d,0)
B.c.ep(r.e,1)
B.c.ep(q.d,0)
B.c.ep(q.e,1)}l=r.d
p=l.length
if(p!==0&&l[0]==="..")throw A.b(A.wB(n+a+'" from "'+s+'".'))
l=t.N
B.c.fO(q.d,0,A.b1(p,"..",!1,l))
p=q.e
p[0]=""
B.c.fO(p,1,A.b1(r.d.length,m.gcf(),!1,l))
m=q.d
l=m.length
if(l===0)return"."
if(l>1&&B.c.gaP(m)==="."){B.c.jo(q.d)
m=q.e
m.pop()
m.pop()
m.push("")}q.b=""
q.jp()
return q.j(0)},
ji(a){var s,r,q=this,p=A.y1(a)
if(p.gao()==="file"&&q.a===$.hI())return p.j(0)
else if(p.gao()!=="file"&&p.gao()!==""&&q.a!==$.hI())return p.j(0)
s=q.fW(q.a.fY(A.y1(p)))
r=q.os(s)
return q.dE(0,r).length>q.dE(0,s).length?s:r}}
A.lS.prototype={
$1(a){return a!==""},
$S:24}
A.lT.prototype={
$1(a){return a.length!==0},
$S:24}
A.u0.prototype={
$1(a){return a==null?"null":'"'+a+'"'},
$S:145}
A.nm.prototype={
k7(a){var s=this.aA(a)
if(s>0)return B.a.t(a,0,s)
return this.bJ(a)?a[0]:null},
fZ(a,b){return a===b}}
A.nJ.prototype={
jp(){var s,r,q=this
for(;;){s=q.d
if(!(s.length!==0&&B.c.gaP(s)===""))break
B.c.jo(q.d)
q.e.pop()}s=q.e
r=s.length
if(r!==0)s[r-1]=""},
fV(){var s,r,q,p,o,n=this,m=A.u([],t.s)
for(s=n.d,r=s.length,q=0,p=0;p<s.length;s.length===r||(0,A.a6)(s),++p){o=s[p]
if(!(o==="."||o===""))if(o==="..")if(m.length!==0)m.pop()
else ++q
else m.push(o)}if(n.b==null)B.c.fO(m,0,A.b1(q,"..",!1,t.N))
if(m.length===0&&n.b==null)m.push(".")
n.d=m
s=n.a
n.e=A.b1(m.length+1,s.gcf(),!0,t.N)
r=n.b
if(r==null||m.length===0||!s.di(r))n.e[0]=""
r=n.b
if(r!=null&&s===$.kM())n.b=A.hH(r,"/","\\")
n.jp()},
j(a){var s,r,q,p,o=this.b
o=o!=null?o:""
for(s=this.d,r=s.length,q=this.e,p=0;p<r;++p)o=o+q[p]+s[p]
o+=B.c.gaP(q)
return o.charCodeAt(0)==0?o:o}}
A.iR.prototype={
j(a){return"PathException: "+this.a},
$iJ:1}
A.oU.prototype={
j(a){return this.gbL()}}
A.nK.prototype={
fB(a){return B.a.W(a,"/")},
bo(a){return a===47},
di(a){var s=a.length
return s!==0&&a.charCodeAt(s-1)!==47},
cE(a,b){if(a.length!==0&&a.charCodeAt(0)===47)return 1
return 0},
aA(a){return this.cE(a,!1)},
bJ(a){return!1},
fY(a){var s
if(a.gao()===""||a.gao()==="file"){s=a.gaQ()
return A.vv(s,0,s.length,B.l,!1)}throw A.b(A.H("Uri "+a.j(0)+" must have scheme 'file:'.",null))},
gbL(){return"posix"},
gcf(){return"/"}}
A.pu.prototype={
fB(a){return B.a.W(a,"/")},
bo(a){return a===47},
di(a){var s=a.length
if(s===0)return!1
if(a.charCodeAt(s-1)!==47)return!0
return B.a.bG(a,"://")&&this.aA(a)===s},
cE(a,b){var s,r,q,p=a.length
if(p===0)return 0
if(a.charCodeAt(0)===47)return 1
for(s=0;s<p;++s){r=a.charCodeAt(s)
if(r===47)return 0
if(r===58){if(s===0)return 0
q=B.a.bn(a,"/",B.a.S(a,"//",s+1)?s+3:s)
if(q<=0)return p
if(!b||p<q+3)return q
if(!B.a.K(a,"file://"))return q
p=A.yj(a,q+1)
return p==null?q:p}}return 0},
aA(a){return this.cE(a,!1)},
bJ(a){return a.length!==0&&a.charCodeAt(0)===47},
fY(a){return a.j(0)},
gbL(){return"url"},
gcf(){return"/"}}
A.pY.prototype={
fB(a){return B.a.W(a,"/")},
bo(a){return a===47||a===92},
di(a){var s=a.length
if(s===0)return!1
s=a.charCodeAt(s-1)
return!(s===47||s===92)},
cE(a,b){var s,r=a.length
if(r===0)return 0
if(a.charCodeAt(0)===47)return 1
if(a.charCodeAt(0)===92){if(r<2||a.charCodeAt(1)!==92)return 1
s=B.a.bn(a,"\\",2)
if(s>0){s=B.a.bn(a,"\\",s+1)
if(s>0)return s}return r}if(r<3)return 0
if(!A.yn(a.charCodeAt(0)))return 0
if(a.charCodeAt(1)!==58)return 0
r=a.charCodeAt(2)
if(!(r===47||r===92))return 0
return 3},
aA(a){return this.cE(a,!1)},
bJ(a){return this.aA(a)===1},
fY(a){var s,r
if(a.gao()!==""&&a.gao()!=="file")throw A.b(A.H("Uri "+a.j(0)+" must have scheme 'file:'.",null))
s=a.gaQ()
if(a.gbI()===""){r=s.length
if(r>=3&&B.a.K(s,"/")&&A.yj(s,1)!=null){A.wM(0,0,r,"startIndex")
s=A.Ec(s,"/","",0)}}else s="\\\\"+a.gbI()+s
r=A.hH(s,"/","\\")
return A.vv(r,0,r.length,B.l,!1)},
mI(a,b){var s
if(a===b)return!0
if(a===47)return b===92
if(a===92)return b===47
if((a^b)!==32)return!1
s=a|32
return s>=97&&s<=122},
fZ(a,b){var s,r
if(a===b)return!0
s=a.length
if(s!==b.length)return!1
for(r=0;r<s;++r)if(!this.mI(a.charCodeAt(r),b.charCodeAt(r)))return!1
return!0},
gbL(){return"windows"},
gcf(){return"\\"}}
A.hL.prototype={
ar(){var s=0,r=A.i(t.H),q=this,p,o,n,m
var $async$ar=A.d(function(a,b){if(a===1)return A.e(b,r)
for(;;)switch(s){case 0:if((q.a.a.a&30)===0){for(p=q.b,o=A.BF(p,p.r,A.p(p).c),n=o.$ti.c;o.l();){m=o.d;(m==null?n.a(m):m).L()}p.aF(0)}s=2
return A.a(q.c.a,$async$ar)
case 2:return A.f(null,r)}})
return A.h($async$ar,r)},
iN(){var s=this.c
if((s.a.a&30)===0)s.L()},
b0(a,b){var s=new A.a9(new A.l($.o,t.D),t.h)
if((this.a.a.a&30)!==0)s.L()
else this.b.q(0,s)
return A.dP(new A.kT(a,s,b),b).J(new A.kU(this,s))}}
A.kT.prototype={
$0(){return this.a.$1(this.b.a)},
$S(){return this.c.h("n<0>()")}}
A.kU.prototype={
$0(){var s=this.b
this.a.b.H(0,s)
if((s.a.a&30)===0)s.L()},
$S:1}
A.cr.prototype={
j(a){return"PowerSyncCredentials<endpoint: "+this.a+" userId: "+A.q(this.c)+" expiresAt: "+A.q(this.d)+">"}}
A.f5.prototype={
es(){var s=this
return A.bC(["op_id",s.a,"op",s.c.c,"type",s.d,"id",s.e,"tx_id",s.b,"data",s.r,"metadata",s.f,"old",s.w],t.N,t.z)},
j(a){var s=this
return"CrudEntry<"+s.b+"/"+s.a+" "+s.c.c+" "+s.d+"/"+s.e+" "+A.q(s.r)+">"},
D(a,b){var s=this
if(b==null)return!1
return b instanceof A.f5&&b.b===s.b&&b.a===s.a&&b.c===s.c&&b.d===s.d&&b.e===s.e&&B.x.bH(b.r,s.r)},
gv(a){var s=this
return A.c_(s.b,s.a,s.c.c,s.d,s.e,B.x.fN(s.r))}}
A.fQ.prototype={
aE(){return"UpdateType."+this.b},
es(){return this.c}}
A.uz.prototype={
$1(a){return new A.bc(A.vC(a.a))},
$S:146}
A.uy.prototype={
$1(a){var s=a.a
return s.gaO(s)},
$S:148}
A.f4.prototype={
j(a){return"CredentialsException: "+this.a},
$iJ:1}
A.dZ.prototype={
j(a){return"SyncProtocolException: "+this.a},
$iJ:1}
A.db.prototype={
j(a){return"SyncResponseException: "+this.a+" "+this.b},
$iJ:1}
A.tL.prototype={
$1(a){var s
A.uA("["+a.d+"] "+a.a.a+": "+a.e.j(0)+": "+a.b)
s=a.r
if(s!=null)A.uA(s)
s=a.w
if(s!=null)A.uA(s)},
$S:43}
A.cY.prototype={
j(a){return v.G.String(this.a)},
gv(a){return A.O(v.G.Number(this.a))},
D(a,b){if(b==null)return!1
return b instanceof A.cY&&this.a===b.a},
$idQ:1}
A.bc.prototype={
cF(a){var s=this.a
if(a instanceof A.bc)return new A.bc(s.cF(a.a))
else return new A.bc(s.cF(A.vC(a.a)))},
fA(a){return this.kq(A.vC(a))}}
A.lm.prototype={
$1(a){return a.b_(this.a,this.b)},
$S(){return this.b.h("n<0>(aI)")}}
A.lk.prototype={
$1(a){return this.jC(a)},
jC(a){var s=0,r=A.i(t.I),q,p
var $async$$1=A.d(function(b,c){if(b===1)return A.e(c,r)
for(;;)switch(s){case 0:s=3
return A.a(A.d3(a,"target",null),$async$$1)
case 3:if(c!=="9223372036854775807"){q=null
s=1
break}s=4
return A.a(a.dA("SELECT 1 FROM ps_crud LIMIT 1"),$async$$1)
case 4:if(c!=null){q=null
s=1
break}s=5
return A.a(a.dA(u.B),$async$$1)
case 5:p=c
q=A.vx(p==null?null:p.i(0,"seq"))
s=1
break
case 1:return A.f(q,r)}})
return A.h($async$$1,r)},
$S:158}
A.ll.prototype={
$1(a){return this.jB(a)},
jB(a){var s=0,r=A.i(t.y),q,p=this,o,n
var $async$$1=A.d(function(b,c){if(b===1)return A.e(c,r)
for(;;)switch(s){case 0:s=3
return A.a(a.iU("SELECT 1 FROM ps_crud LIMIT 1"),$async$$1)
case 3:n=c
if(!n.gE(n)){q=!1
s=1
break}s=4
return A.a(a.iU(u.B),$async$$1)
case 4:o=c
if(A.O(o.gah(o).i(0,"seq"))!==p.a){q=!1
s=1
break}s=5
return A.a(A.d3(a,"target",p.b),$async$$1)
case 5:q=!0
s=1
break
case 1:return A.f(q,r)}})
return A.h($async$$1,r)},
$S:160}
A.lg.prototype={
$1(a){return this.jA(a)},
jA(a){var s=0,r=A.i(t.N),q,p=this,o
var $async$$1=A.d(function(b,c){if(b===1)return A.e(c,r)
for(;;)switch(s){case 0:s=3
return A.a(A.iT(a,p.a,p.b),$async$$1)
case 3:o=c
o.toString
q=o
s=1
break
case 1:return A.f(q,r)}})
return A.h($async$$1,r)},
$S:42}
A.dH.prototype={
j(a){return this.a},
$iJ:1}
A.ly.prototype={
h6(a,b){var s=this.b
return A.B2(new A.ao(s,A.p(s).h("ao<1>")),a,this.a,"waitForCheckpointRequestsReady",new A.lz(this,b),t.hi)},
oJ(a){return this.h6(a,!0)}}
A.lz.prototype={
$1(a){var s,r,q
if(a instanceof A.h4)throw A.b(B.z)
s=a instanceof A.ej
r=s?a.a:null
if(s){q=r.giB()
if(q!=null)A.ig(q.a,q.b)
return!0}if(a instanceof A.hi){if(this.b&&(this.a.c.a.a&30)===0)this.a.c.L()
return!1}},
$S:56}
A.ca.prototype={}
A.hi.prototype={}
A.ej.prototype={}
A.h4.prototype={}
A.fq.prototype={$iar:1,$ib4:1}
A.dN.prototype={$iar:1}
A.lx.prototype={}
A.fP.prototype={$iar:1,$ib4:1}
A.lV.prototype={}
A.lW.prototype={
$1(a){return A.zI(t.f.a(a))},
$S:58}
A.mw.prototype={
es(){var s,r,q,p,o=t.N,n=A.S(o,t.dV)
for(s=this.a,s=new A.aF(s,A.p(s).h("aF<1,2>")).gA(0),r=t.S;s.l();){q=s.d
p=q.a
q=q.b.a
n.m(0,p,A.bC(["priority",q[1],"at_last",q[0],"since_last",q[2],"target_count",q[3]],o,r))}return A.bC(["buckets",n],o,t.X)}}
A.mx.prototype={
$2(a,b){var s
t.f.a(b)
s=A.O(b.i(0,"priority"))
return new A.K(a,new A.kd([A.O(b.i(0,"at_last")),s,A.O(b.i(0,"since_last")),A.O(b.i(0,"target_count"))]),t.lx)},
$S:59}
A.fc.prototype={$iar:1,$ib4:1}
A.dI.prototype={$iar:1}
A.f8.prototype={$iar:1,$ib4:1}
A.f_.prototype={$iar:1,$ib4:1}
A.fg.prototype={$iar:1,$ib4:1}
A.fN.prototype={$iar:1,$ib4:1}
A.nl.prototype={}
A.fK.prototype={}
A.lw.prototype={}
A.fo.prototype={
D(a,b){if(b==null)return!1
return b instanceof A.fo},
gv(a){return B.a.gv("legacy")}}
A.d6.prototype={
D(a,b){var s
if(b==null)return!1
if(b instanceof A.d6)s=b.a.a===this.a.a
else s=!1
return s},
gv(a){return B.b.gv(this.a.a)}}
A.oV.prototype={
aE(){return"SyncClientImplementation."+this.b}}
A.aJ.prototype={
j(a){var s,r,q=this,p=A.u([],t.iE),o=q.a
if(o!=null)p.push(new A.N("core",o.a))
s=q.b
if(s!=null)p.push(new A.N("uploading",s))
r=q.c
if(r!=null)p.push(new A.N("downloadError",A.wW(null,r)))
r=q.d
if(r!=null)p.push(new A.N("uploadError",A.wW(null,r)))
return"SyncStatusUpdate("+new A.a8(p,new A.p2(),t.eK).bp(0,", ")+")"}}
A.p2.prototype={
$1(a){return a.a+": "+A.q(a.b)},
$S:60}
A.dL.prototype={
es(){var s,r,q,p,o=this,n=o.d,m=t.N
n=A.bC(["total",n.b,"downloaded",n.a],m,t.S)
s=o.w
A:{if(s==null){r=null
break A}r=1000*s.a+s.b
break A}q=o.x
B:{if(q==null){p=null
break B}p=1000*q.a+q.b
break B}return A.bC(["name",o.a,"parameters",o.b,"priority",o.c,"progress",n,"active",o.e,"is_default",o.f,"has_explicit_subscription",o.r,"expires_at",r,"last_synced_at",p],m,t.X)}}
A.us.prototype={
$0(){var s=this,r=s.b,q=s.a,p=s.d,o=A.a5(r).h("@<1>").I(p.h("ac<0>")).h("a8<1,2>"),n=A.an(new A.a8(r,new A.ur(q,s.c,p),o),o.h("X.E"))
q.a=n},
$S:0}
A.ur.prototype={
$1(a){var s=this.b
return a.az(new A.up(s,this.c),new A.uq(this.a,s),s.gfu())},
$S(){return this.c.h("ac<0>(B<0>)")}}
A.up.prototype={
$1(a){return this.a.q(0,a)},
$S(){return this.b.h("~(0)")}}
A.uq.prototype={
$0(){var s=0,r=A.i(t.H),q=1,p=[],o=[],n=this,m,l,k,j,i
var $async$$0=A.d(function(a,b){if(a===1){p.push(b)
s=q}for(;;)switch(s){case 0:j=n.a
s=!j.b?2:3
break
case 2:j.b=!0
q=5
j=j.a
j.toString
s=8
return A.a(A.kE(j),$async$$0)
case 8:o.push(7)
s=6
break
case 5:q=4
i=p.pop()
m=A.E(i)
l=A.M(i)
n.b.af(m,l)
o.push(7)
s=6
break
case 4:o=[1]
case 6:q=1
n.b.n()
s=o.pop()
break
case 7:case 3:return A.f(null,r)
case 1:return A.e(p.at(-1),r)}})
return A.h($async$$0,r)},
$S:3}
A.ut.prototype={
$0(){var s=this.a,r=s.a
if(r!=null&&!s.b)return A.kE(r)},
$S:39}
A.uu.prototype={
$0(){var s=this.a.a
if(s!=null)return A.E_(s)},
$S:0}
A.uv.prototype={
$0(){var s=this.a.a
if(s!=null)return A.E4(s)},
$S:0}
A.u3.prototype={
$1(a){return a.u()},
$S:61}
A.uI.prototype={
$1(a){var s=this.a
s.q(0,a)
s.n()},
$S(){return this.b.h("D(0)")}}
A.uJ.prototype={
$2(a,b){var s
if(this.a.a)throw A.b(a)
else{s=this.b
s.af(a,b)
s.n()}},
$S:7}
A.uH.prototype={
$0(){var s=0,r=A.i(t.H),q=this
var $async$$0=A.d(function(a,b){if(a===1)return A.e(b,r)
for(;;)switch(s){case 0:q.a.a=!0
s=2
return A.a(q.b,$async$$0)
case 2:return A.f(null,r)}})
return A.h($async$$0,r)},
$S:3}
A.pv.prototype={
$1(a){var s,r,q,p=this
try{if(p.a.$1(a)){p.b.L()
p.c.u()}}catch(q){s=A.E(q)
r=A.M(q)
p.b.b7(s,r)
p.c.u()}},
$S(){return this.d.h("~(0)")}}
A.pw.prototype={
$0(){var s=this.a
if((s.a.a&30)===0){s.ac(new A.bA(this.b))
this.c.u()}},
$S:1}
A.ei.prototype={
q(a,b){var s,r,q,p,o,n,m,l,k,j,i,h=this,g=null,f="Stream is already closed"
for(s=J.aa(b),r=h.b,q=h.a.a,p=0;p<s.gk(b);){o=s.gk(b)-p
n=h.d
m=h.c
if(n!=null){l=Math.min(o,m)
k=p+l
if(p<0)A.r(A.ab(p,0,g,"start",g))
if(p>k)A.r(A.ab(k,p,g,"end",g))
n.ho(b,p,k)
if((h.c-=l)===0){m=B.e.gau(n.a)
j=n.a
j=J.cL(m,j.byteOffset,n.b*j.BYTES_PER_ELEMENT)
if((q.e&2)!==0)A.r(A.C(f))
q.bS(j)
h.d=null
h.c=4}p=k}else{l=Math.min(o,m)
i=J.zh(B.af.gau(r))
m=4-h.c
B.e.R(i,m,m+l,b,p)
p+=l
if((h.c-=l)===0){m=h.c=r.getInt32(0,!0)-4
if(m<5){j=A.e7()
if((q.e&2)!==0)A.r(A.C(f))
q.eK(new A.dZ("Invalid length for bson: "+m),j)}m=new A.bd(new Uint8Array(0),0)
m.ho(i,0,g)
h.d=m}}}},
af(a,b){this.a.af(a,b)},
n(){var s=this
if(s.d!=null||s.c!==4)s.a.af(new A.dZ("Pending data when stream was closed"),A.e7())
s.a.a.Z()},
$iah:1,
gk(a){return this.b}}
A.oE.prototype={
ar(){var s=0,r=A.i(t.H),q=this,p
var $async$ar=A.d(function(a,b){if(a===1)return A.e(b,r)
for(;;)switch(s){case 0:p=q.at
s=p!=null?2:3
break
case 2:q.w.n()
s=4
return A.a(A.zW(new A.N(p.ar(),q.ch.n()),t.H,t.z),$async$ar)
case 4:case 3:q.y.n()
q.Q.n()
return A.f(null,r)}})
return A.h($async$ar,r)},
cN(){var s=0,r=A.i(t.H),q=1,p=[],o=[],n=this,m,l,k,j,i,h,g
var $async$cN=A.d(function(a,b){if(a===1){p.push(b)
s=q}for(;;)switch(s){case 0:g=A.zr()
n.at=g
m=g
q=2
s=5
return A.a(n.co(),$async$cN)
case 5:h=n.c
l=h.a
k=h.b
j=null
if(k!=null)j=n.cl(m,k)
else if(l!=null)j=n.cY(l,m)
h=t.M
i=A.u([],h)
if(j!=null)J.hK(i,A.im(j,new A.oS(n,m),t.H,t.K))
if(l!=null)J.zf(i,A.u([n.cQ(m,l),n.cX(l,m)],h))
s=6
return A.a(A.uT(i,t.H),$async$cN)
case 6:o.push(4)
s=3
break
case 2:o=[1]
case 3:q=1
i=n.as
i.a=B.a5
i.b.q(0,B.a5)
m.iN()
s=o.pop()
break
case 4:return A.f(null,r)
case 1:return A.e(p.at(-1),r)}})
return A.h($async$cN,r)},
eq(){var s=0,r=A.i(t.g2),q,p=2,o=[],n=this,m,l,k,j,i,h,g
var $async$eq=A.d(function(a,b){if(a===1){o.push(b)
s=p}for(;;)switch(s){case 0:h=n.d.w
if(!((h==null?B.r:h) instanceof A.d6))throw A.b(B.b6)
m=n.c.a
if(m==null)throw A.b(B.z)
l=n.at
if(l==null||(l.a.a.a&30)!==0)throw A.b(B.z)
p=4
s=7
return A.a(n.ic(m,l),$async$eq)
case 7:k=b
h=v.G.BigInt(k)
q=new A.cY(h)
s=1
break
p=2
s=6
break
case 4:p=3
g=o.pop()
j=A.E(g)
if(A.eJ(l,j))throw A.b(B.z)
throw g
s=6
break
case 3:s=2
break
case 6:case 1:return A.f(q,r)
case 2:return A.e(o.at(-1),r)}})
return A.h($async$eq,r)},
co(){var s=0,r=A.i(t.N),q,p=this,o
var $async$co=A.d(function(a,b){if(a===1)return A.e(b,r)
for(;;)switch(s){case 0:o=p.cx
s=o==null?3:5
break
case 3:s=6
return A.a(A.lh(p.b),$async$co)
case 6:b=p.cx=b
s=4
break
case 5:b=o
case 4:q=b
s=1
break
case 1:return A.f(q,r)}})
return A.h($async$co,r)},
cQ(a,b){return this.l7(a,b)},
l7(a1,a2){var s=0,r=A.i(t.H),q,p=2,o=[],n=this,m,l,k,j,i,h,g,f,e,d,c,b,a,a0
var $async$cQ=A.d(function(a3,a4){if(a3===1){o.push(a4)
s=p}for(;;)switch(s){case 0:g=a1.a.a,f=n.f,e=n.Q,d=n.ax,c=t.U,b=t.H
case 3:if(!((g.a&30)===0)){s=4
break}m=!1
p=6
l=null
s=9
return A.a(d.bK(new A.oH(n,a1,a2),n.dJ(a1),c),$async$cQ)
case 9:k=a4
l=k.a
m=!l
p=2
s=8
break
case 6:p=5
a0=o.pop()
j=A.E(a0)
i=A.M(a0)
if(A.eJ(a1,j)){s=1
break}m=!0
h=A.Dc(j)
f.P(B.i,"Sync error: "+A.q(h),j,i)
if(!e.gal())A.r(e.ak())
e.a1(new A.aJ(null,null,j,null))
s=8
break
case 5:s=2
break
case 8:s=(g.a&30)===0&&m?10:11
break
case 10:s=12
return A.a(a1.b0(new A.oI(n),b),$async$cQ)
case 12:case 11:s=3
break
case 4:case 1:return A.f(q,r)
case 2:return A.e(o.at(-1),r)}})
return A.h($async$cQ,r)},
cl(a,b){return this.l4(a,b)},
l4(a,b){var s=0,r=A.i(t.H),q=1,p=[],o=[],n=this,m,l,k
var $async$cl=A.d(function(c,d){if(c===1){p.push(d)
s=q}for(;;)switch(s){case 0:l=n.w
k=t.H
l=new A.bN(A.bz(A.yq(A.u([n.r,new A.a4(l,A.p(l).h("a4<1>"))],t.i3),k),"stream",t.K))
q=2
m=n.ay
case 5:s=7
return A.a(l.l(),$async$cl)
case 7:if(!d){s=6
break}l.gp()
s=8
return A.a(m.bK(new A.oF(n,a,b),n.dJ(a),k),$async$cl)
case 8:s=5
break
case 6:o.push(4)
s=3
break
case 2:o=[1]
case 3:q=1
s=9
return A.a(l.u(),$async$cl)
case 9:s=o.pop()
break
case 4:return A.f(null,r)
case 1:return A.e(p.at(-1),r)}})
return A.h($async$cl,r)},
bV(a,b){return this.l5(a,b)},
l5(a8,a9){var s=0,r=A.i(t.H),q,p=2,o=[],n=[],m=this,l,k,j,i,h,g,f,e,d,c,b,a,a0,a1,a2,a3,a4,a5,a6,a7
var $async$bV=A.d(function(b0,b1){if(b0===1){o.push(b1)
s=p}for(;;)switch(s){case 0:a6=null
f=a8.a.a,e=m.Q,d=m.c.a,c=d!=null,b=m.f,a=a9.goG(),a0=t.H,a1=m.b,a2=m.ch
case 3:if(!((f.a&30)===0)){s=4
break}l=!1
p=6
s=9
return A.a(A.lj(a1),$async$bV)
case 9:k=b1
s=k!=null?10:12
break
case 10:if(!e.gal())A.r(e.ak())
e.a1(new A.aJ(null,!0,null,null))
a3=k.a
a4=a6
if(a3===(a4==null?null:a4.a)){b.P(B.i,"Potentially previously uploaded CRUD entries are still present in the upload queue. \n                Make sure to handle uploads and complete CRUD transactions or batches by calling and awaiting their [.complete()] method.\n                The next upload iteration will be delayed.",null,null)
a3=A.wi("Delaying due to previously encountered CRUD item.")
throw A.b(a3)}a6=k
s=13
return A.a(a8.b0(a,a0),$async$bV)
case 13:if(!e.gal())A.r(e.ak())
e.a1(new A.aJ(null,null,null,B.v))
s=11
break
case 12:j=d
i=null
s=j!=null?14:15
break
case 14:i=j
s=16
return A.a(m.it(i,a8),$async$bV)
case 16:l=b1
case 15:n=[4]
s=7
break
case 11:n.push(8)
s=7
break
case 6:p=5
a7=o.pop()
h=A.E(a7)
g=A.M(a7)
a6=null
if(A.eJ(a8,h)){n=[1]
s=7
break}b.P(B.i,"Data upload error",h,g)
if(!e.gal())A.r(e.ak())
e.a1(new A.aJ(null,null,null,h))
s=17
return A.a(m.dJ(a8),$async$bV)
case 17:if(c){a3=m.z
a3=(a3==null?null:a3.b)!==!0}else a3=!1
if(a3){n=[4]
s=7
break}b.P(B.i,"Caught exception when uploading. Upload will retry after a delay",h,g)
n.push(8)
s=7
break
case 5:n=[2]
case 7:p=2
if(!e.gal())A.r(e.ak())
e.a1(new A.aJ(null,!1,null,null))
if((f.a&30)===0&&l){if(!a2.gal())A.r(a2.ak())
a2.a1(B.a4)}s=n.pop()
break
case 8:s=3
break
case 4:case 1:return A.f(q,r)
case 2:return A.e(o.at(-1),r)}})
return A.h($async$bV,r)},
cY(a,b){return this.m2(a,b)},
m2(a,b){var s=0,r=A.i(t.H),q,p=2,o=[],n=this,m,l,k,j,i,h,g,f,e
var $async$cY=A.d(function(c,d){if(c===1){o.push(d)
s=p}for(;;)switch(s){case 0:j=b.a.a,i=n.f,h=n.Q,g=n.ch
case 3:if(!((j.a&30)===0)){s=4
break}p=6
s=9
return A.a(n.it(a,b),$async$cY)
case 9:m=d
if(m){if(!g.gal())A.r(g.ak())
g.a1(B.a4)}if(!h.gal())A.r(h.ak())
h.a1(new A.aJ(null,null,null,B.v))
s=1
break
p=2
s=8
break
case 6:p=5
e=o.pop()
l=A.E(e)
k=A.M(e)
if(A.eJ(b,l)){s=1
break}i.P(B.i,"Error requesting checkpoint after crud upload",l,k)
if(!h.gal())A.r(h.ak())
h.a1(new A.aJ(null,null,null,l))
s=10
return A.a(n.dJ(b),$async$cY)
case 10:s=8
break
case 5:s=2
break
case 8:s=3
break
case 4:h.q(0,new A.aJ(null,!1,null,null))
case 1:return A.f(q,r)
case 2:return A.e(o.at(-1),r)}})
return A.h($async$cY,r)},
it(a,b){return A.eX(this.b,new A.oR(this,a,b))},
eO(a,b){var s=a.r
s.m(0,"Authorization","Token "+b.b)
s.a7(0,this.CW)},
ic(a,b){return b.b0(new A.oQ(this,a),t.N)},
b4(a,b,c,d){return this.m0(a,b,c,d)},
ib(a,b,c){return this.b4(a,b,c,null)},
m0(a,b,c,d){var s=0,r=A.i(t.N),q,p=this,o,n,m,l,k,j,i
var $async$b4=A.d(function(e,f){if(e===1)return A.e(f,r)
for(;;)switch(s){case 0:s=d==null?3:4
break
case 3:s=5
return A.a(p.co(),$async$b4)
case 5:d=f
case 4:o=b.a.e8(d,c,a)
s=6
return A.a(t.cI.b(o)?o:A.bK(o,t.T),$async$b4)
case 6:n=f
if(n!=null){q=n
s=1
break}o=b.a
s=7
return A.a(o.cq(a),$async$b4)
case 7:m=f
if(m==null)throw A.b(A.uP("Not logged in"))
l=A.uM("POST",A.df(m.a).dq("sync/checkpoint-request"),a)
k=t.N
l.siJ(B.h.fE(A.bC(["client_id",d,"checkpoint_request_id",c],k,k),null))
p.eO(l,m)
k=l.r
k.m(0,"Accept","application/json")
k.m(0,"Content-Type","application/json")
i=A
s=9
return A.a(p.y.ap(l),$async$b4)
case 9:s=8
return A.a(i.j_(f),$async$b4)
case 8:j=f
k=j.b
s=k===401?10:11
break
case 10:s=12
return A.a(o.c8(!0,a),$async$b4)
case 12:case 11:if(k===404)throw A.b(B.b5)
if(k!==200)throw A.b(A.wV(j))
q=A.ak(J.eU(J.eU(B.h.c5(A.vM(A.vz(j.e)).aI(j.w),null),"data"),"checkpoint_request_id"))
s=1
break
case 1:return A.f(q,r)}})
return A.h($async$b4,r)},
bX(a,b){return this.lg(a,b)},
lg(a,b){var s=0,r=A.i(t.N),q,p=this,o,n,m,l,k
var $async$bX=A.d(function(c,d){if(c===1)return A.e(d,r)
for(;;)switch(s){case 0:m=t.J
s=3
return A.a(b.b0(new A.oJ(a),m),$async$bX)
case 3:l=d
if(l==null)throw A.b(A.uP("Not logged in"))
k=A
s=4
return A.a(p.co(),$async$bX)
case 4:o=k.q(d)
s=5
return A.a(b.b0(new A.oK(p,A.df(l.a).dq("write-checkpoint2.json?client_id="+o),l),t.b),$async$bX)
case 5:n=d
o=n.b
s=o===401?6:7
break
case 6:s=8
return A.a(b.b0(new A.oL(a),m),$async$bX)
case 8:case 7:if(o!==200)throw A.b(A.wV(n))
q=A.ak(J.eU(J.eU(B.h.c5(A.vM(A.vz(n.e)).aI(n.w),null),"data"),"write_checkpoint"))
s=1
break
case 1:return A.f(q,r)}})
return A.h($async$bX,r)},
dS(a,b){return this.m7(a,b)},
m7(a,b){var s=0,r=A.i(t.U),q,p=this,o,n
var $async$dS=A.d(function(c,d){if(c===1)return A.e(d,r)
for(;;)switch(s){case 0:n=p.f
n.P(B.m,"Starting Rust sync iteration",null,null)
s=3
return A.a(new A.qd(p,a,b).kx(),$async$dS)
case 3:o=d
n.P(B.m,"Ending Rust sync iteration. Immediate restart: "+o.a,null,null)
q=o
s=1
break
case 1:return A.f(q,r)}})
return A.h($async$dS,r)},
c_(a,b,c){return this.lO(a,b,c)},
lO(a,b,c){var s=0,r=A.i(t.n),q,p=this,o,n,m,l,k,j
var $async$c_=A.d(function(d,e){if(d===1)return A.e(e,r)
for(;;)switch(s){case 0:l=b.a
s=3
return A.a(l.cq(c),$async$c_)
case 3:k=e
if(k==null)throw A.b(A.uP("Not logged in"))
o=A.uM("POST",A.df(k.a).dq("sync/stream"),c)
p.eO(o,k)
n=o.r
n.m(0,"Content-Type","application/json")
n.m(0,"Accept","application/vnd.powersync.bson-stream;q=0.9,application/x-ndjson;q=0.8")
o.siJ(B.h.fE(a,null))
s=4
return A.a(p.y.ap(o),$async$c_)
case 4:m=e
n=m.b
s=n===401?5:6
break
case 5:s=7
return A.a(l.c8(!0,c),$async$c_)
case 7:case 6:s=n!==200?8:9
break
case 8:j=A
s=10
return A.a(A.oW(m),$async$c_)
case 10:throw j.b(e)
case 9:q=m
s=1
break
case 1:return A.f(q,r)}})
return A.h($async$c_,r)},
cX(a,b){return this.m_(a,b)},
m_(a,b){var s=0,r=A.i(t.H),q,p=2,o=[],n=this,m,l,k,j,i,h,g,f,e,d
var $async$cX=A.d(function(c,a0){if(c===1){o.push(a0)
s=p}for(;;)switch(s){case 0:e={}
e.a=null
A:{k=n.d.w
if(k==null)k=B.r
j=k instanceof A.d6
i=j?k.a:null
if(j){e.a=i
break A}s=1
break}j=b.a.a,h=n.f,g=t.H
case 3:if(!((j.a&30)===0)){s=4
break}p=6
s=9
return A.a(b.b0(new A.oO(e,n,a),g),$async$cX)
case 9:p=2
s=8
break
case 6:p=5
d=o.pop()
m=A.E(d)
l=A.M(d)
if((j.a&30)!==0){s=1
break}h.P(B.i,"Error retrying checkpoint request",m,l)
s=10
return A.a(n.hG(b,e.a),$async$cX)
case 10:s=8
break
case 5:s=2
break
case 8:s=3
break
case 4:case 1:return A.f(q,r)
case 2:return A.e(o.at(-1),r)}})
return A.h($async$cX,r)},
bi(a,b,c){return this.lZ(a,b,c)},
lZ(a,b,c){var s=0,r=A.i(t.H),q,p=this,o,n,m,l,k,j,i
var $async$bi=A.d(function(d,e){if(d===1)return A.e(e,r)
for(;;)switch(s){case 0:k=new A.oM(p,c)
j=p.as
s=3
return A.a(j.h6(c,!1),$async$bi)
case 3:s=4
return A.a(k.$0(),$async$bi)
case 4:o=e
n=A.vA(b)
c.J(n.b)
s=5
return A.a(n.a,$async$bi)
case 5:i=o==null
if(i)e=i
else{s=6
break}s=7
break
case 6:i=o
s=8
return A.a(k.$0(),$async$bi)
case 8:e=!i.D(0,e)
case 7:if(e){s=1
break}k=p.z
m=k==null?null:k.r
k=!1
if(m!=null){l=m.a>=o.a
k=l}if(k){s=1
break}s=9
return A.a(j.h6(c,!1),$async$bi)
case 9:p.f.P(B.p,"Retry checkpoint request "+o.j(0),null,null)
s=10
return A.a(p.ib(c,a,v.G.String(o.a)),$async$bi)
case 10:case 1:return A.f(q,r)}})
return A.h($async$bi,r)},
hG(a,b){return a.b0(new A.oG(this,b),t.H)},
dJ(a){return this.hG(a,null)},
dU(){var s=0,r=A.i(t.y),q,p=this
var $async$dU=A.d(function(a,b){if(a===1)return A.e(b,r)
for(;;)switch(s){case 0:if(p.c.b!=null){q=!0
s=1
break}s=3
return A.a(A.li(p.b),$async$dU)
case 3:q=!b
s=1
break
case 1:return A.f(q,r)}})
return A.h($async$dU,r)}}
A.oS.prototype={
$2(a,b){if(A.eJ(this.b,a))return
this.a.f.P(B.i,"Error in crud upload loop",a,b)},
$S:7}
A.oH.prototype={
$0(){return this.a.dS(this.b,this.c)},
$S:62}
A.oI.prototype={
$1(a){var s=this.a,r=s.d.d,q=A.vA(r==null?B.u:r),p=q.b
a.J(p)
s.as.c.a.J(p)
return q.a},
$S:19}
A.oF.prototype={
$0(){return this.a.bV(this.b,this.c)},
$S:3}
A.oR.prototype={
$0(){var s,r,q=this.a,p=q.d.w
if(p==null)p=B.r
s=this.b
r=this.c
if(p instanceof A.fo)return q.bX(s,r)
else return q.ic(s,r)},
$S:64}
A.oQ.prototype={
$1(a){return this.jN(a)},
jN(a){var s=0,r=A.i(t.N),q,p=this,o,n,m,l
var $async$$1=A.d(function(b,c){if(b===1)return A.e(c,r)
for(;;)switch(s){case 0:o=p.a
s=3
return A.a(o.as.oJ(a),$async$$1)
case 3:n=o
m=a
l=p.b
s=5
return A.a(A.uN(o.b,new A.oP(),a,t.N),$async$$1)
case 5:s=4
return A.a(n.ib(m,l,c),$async$$1)
case 4:q=c
s=1
break
case 1:return A.f(q,r)}})
return A.h($async$$1,r)},
$S:65}
A.oP.prototype={
$1(a){return A.nM(a)},
$S:42}
A.oJ.prototype={
$1(a){return this.a.a.cq(a)},
$S:26}
A.oK.prototype={
$1(a){return this.jL(a)},
jL(a){var s=0,r=A.i(t.b),q,p=this,o,n,m
var $async$$1=A.d(function(b,c){if(b===1)return A.e(c,r)
for(;;)switch(s){case 0:o=A.uM("GET",p.b,a)
n=p.a
n.eO(o,p.c)
o.r.m(0,"Accept","application/json")
m=A
s=4
return A.a(n.y.ap(o),$async$$1)
case 4:s=3
return A.a(m.j_(c),$async$$1)
case 3:q=c
s=1
break
case 1:return A.f(q,r)}})
return A.h($async$$1,r)},
$S:67}
A.oL.prototype={
$1(a){return this.a.a.c8(!0,a)},
$S:26}
A.oO.prototype={
$1(a){return this.b.bi(this.c,this.a.a,a)},
$S:19}
A.oM.prototype={
$0(){return A.uN(this.a.b,new A.oN(),this.b,t.fo)},
$S:68}
A.oN.prototype={
$1(a){return this.jM(a)},
jM(a){var s=0,r=A.i(t.fo),q,p
var $async$$1=A.d(function(b,c){if(b===1)return A.e(c,r)
for(;;)switch(s){case 0:s=3
return A.a(A.d3(a,"current",null),$async$$1)
case 3:p=c
q=p==null?null:new A.cY(v.G.BigInt(p))
s=1
break
case 1:return A.f(q,r)}})
return A.h($async$$1,r)},
$S:69}
A.oG.prototype={
$1(a){var s,r=this.b
if(r==null){r=this.a.d.d
if(r==null)r=B.u}s=A.vA(r)
a.J(s.b)
return s.a},
$S:19}
A.tG.prototype={
$0(){var s,r,q=this.b
if((q.a.a&30)===0){s=this.a
r=s.a
if(r!=null)r.u()
s.a=null
q.L()}},
$S:0}
A.qd.prototype={
hI(a){var s=this.a.e,r=A.a5(s).h("a8<1,a3<j,@>>")
s=A.an(new A.a8(s,new A.qe(),r),r.h("X.E"))
return s},
kx(){return this.b.b0(new A.qk(this),t.U)},
dT(){var s=0,r=A.i(t.ks),q,p=this,o,n,m,l
var $async$dT=A.d(function(a,b){if(a===1)return A.e(b,r)
for(;;)switch(s){case 0:o=t.N
n=A.S(o,t.z)
m=p.a
l=m.d
n.m(0,"app_metadata",A.AA(l))
n.m(0,"parameters",A.AB(l))
n.m(0,"schema",B.h.aI(m.a))
n.m(0,"include_defaults",l.f!==!1)
n.m(0,"active_streams",p.hI(m.e))
m=l.w
n.m(0,"checkpoint_mode",(m==null?B.r:m) instanceof A.d6?"requests":"legacy")
if(l.x)n.m(0,"diagnostics",A.S(o,t.X))
s=3
return A.a(p.bh("start",B.h.b8(n)),$async$dT)
case 3:q=b
s=1
break
case 1:return A.f(q,r)}})
return A.h($async$dT,r)},
cZ(a,b){return this.m8(a,b)},
m8(a,b){var s=0,r=A.i(t.H),q=1,p=[],o=[],n=this,m,l,k,j,i,h,g
var $async$cZ=A.d(function(c,d){if(c===1){p.push(d)
s=q}for(;;)switch(s){case 0:q=3
j=n.a
i=b.a.a
s=6
return A.a(j.b4(i,n.c,a.b,a.a),$async$cZ)
case 6:m=d
s=7
return A.a(A.uN(j.b,new A.qj(m),i,t.H),$async$cZ)
case 7:j=j.as
i=new A.ej(new A.fS(null))
j.a=i
j.b.q(0,i)
o.push(5)
s=4
break
case 3:q=2
g=p.pop()
l=A.E(g)
k=A.M(g)
if((b.a.a.a&30)===0){j=n.a
j.ch.q(0,new A.f0(l,k))
j=j.as
i=new A.ej(new A.id(l,k))
j.a=i
j.b.q(0,i)}o.push(5)
s=4
break
case 2:o=[1]
case 4:q=1
b.iN()
b.ar()
s=o.pop()
break
case 5:return A.f(null,r)
case 1:return A.e(p.at(-1),r)}})
return A.h($async$cZ,r)},
lT(a,b){return A.E7(this.a.c_(a,this.c,b),t.n).mE(new A.qi(),t.o)},
aN(a){return this.ll(a)},
ll(b5){var s=0,r=A.i(t.U),q,p=2,o=[],n=[],m=this,l,k,j,i,h,g,f,e,d,c,b,a,a0,a1,a2,a3,a4,a5,a6,a7,a8,a9,b0,b1,b2,b3,b4
var $async$aN=A.d(function(b6,b7){if(b6===1){o.push(b7)
s=p}for(;;)switch(s){case 0:b3=!1
p=4
a2=new A.bN(A.bz(b5,"stream",t.K))
p=8
a3=t.Y,a4=m.a,a5=a4.f,a6=m.b.a.a,a7=t.p,a4=a4.w
case 11:s=13
return A.a(a2.l(),$async$aN)
case 13:if(!b7){s=12
break}l=a2.gp()
if((a6.a&30)!==0){s=12
break}k=null
j=l
i=null
h=!1
s=j instanceof A.dK?15:16
break
case 15:s=17
return A.a(m.bh("connection",l.b),$async$aN)
case 17:k=b7
s=14
break
case 16:g=null
if(j instanceof A.cs){if(h)a8=i
else{h=!0
a9=j.a
i=a9
a8=a9}a8=a7.b(a8)
if(a8){if(h)b0=i
else{h=!0
a9=j.a
i=a9
b0=a9}g=a7.a(b0)}}else a8=!1
s=a8?18:19
break
case 18:if(!m.d){a8=a4.b
if(a8>=4)A.r(a4.aq())
if((a8&1)!==0)a4.a1(null)
else if((a8&3)===0){a8=a4.bW()
b0=new A.bu(null)
b1=a8.c
if(b1==null)a8.b=a8.c=b0
else{b1.sbs(b0)
a8.c=b0}}m.d=!0}s=20
return A.a(m.bh("line_binary",g),$async$aN)
case 20:k=b7
s=14
break
case 19:f=null
a8=j instanceof A.cs
if(a8){if(h)b0=i
else{h=!0
a9=j.a
i=a9
b0=a9}A.ak(b0)
if(h)b0=i
else{h=!0
a9=j.a
i=a9
b0=a9}f=A.ak(b0)}s=a8?21:22
break
case 21:if(!m.d){a8=a4.b
if(a8>=4)A.r(a4.aq())
if((a8&1)!==0)a4.a1(null)
else if((a8&3)===0){a8=a4.bW()
b0=new A.bu(null)
b1=a8.c
if(b1==null)a8.b=a8.c=b0
else{b1.sbs(b0)
a8.c=b0}}m.d=!0}s=23
return A.a(m.bh("line_text",f),$async$aN)
case 23:k=b7
s=14
break
case 22:s=j instanceof A.fR?24:25
break
case 24:s=26
return A.a(m.fe("completed_upload"),$async$aN)
case 26:k=b7
s=14
break
case 25:s=j instanceof A.fM?27:28
break
case 27:s=29
return A.a(m.fe("refreshed_token"),$async$aN)
case 29:k=b7
s=14
break
case 28:e=null
a8=j instanceof A.ff
if(a8)e=j.a
s=a8?30:31
break
case 30:s=32
return A.a(m.bh("update_subscriptions",B.h.b8(m.hI(e))),$async$aN)
case 32:k=b7
s=14
break
case 31:d=null
c=null
a8=j instanceof A.f0
if(a8){d=j.a
c=j.b}if(a8)A.ig(d,c)
case 14:a8=J.a0(k)
case 33:if(!a8.l()){s=34
break}b=a8.gp()
a=b
if(a instanceof A.dN){a5.P(B.i,"Received EstablishSyncStream connection while already connected.",null,null)
s=33
break}a0=null
b0=a instanceof A.dI
if(b0)a0=a.a
if(b0){b3=a0
n=[7]
s=9
break}a1=null
b0=a3.b(a)
if(b0)a1=a
s=b0?35:36
break
case 35:s=37
return A.a(m.bY(a1),$async$aN)
case 37:case 36:s=33
break
case 34:s=11
break
case 12:n.push(10)
s=9
break
case 8:n=[4]
case 9:p=4
s=38
return A.a(a2.u(),$async$aN)
case 38:s=n.pop()
break
case 10:case 7:p=2
s=6
break
case 4:p=3
b4=o.pop()
if(A.E(b4) instanceof A.ct){if((m.b.a.a.a&30)===0)throw b4}else throw b4
s=6
break
case 3:s=2
break
case 6:q=new A.hk(b3)
s=1
break
case 1:return A.f(q,r)
case 2:return A.e(o.at(-1),r)}})
return A.h($async$aN,r)},
d_(){var s=0,r=A.i(t.H),q=this,p,o,n,m
var $async$d_=A.d(function(a,b){if(a===1)return A.e(b,r)
for(;;)switch(s){case 0:m=J
s=2
return A.a(q.fe("stop"),$async$d_)
case 2:p=m.a0(b),o=t.Y
case 3:if(!p.l()){s=4
break}n=p.gp()
s=o.b(n)?5:6
break
case 5:s=7
return A.a(q.bY(n),$async$d_)
case 7:case 6:s=3
break
case 4:return A.f(null,r)}})
return A.h($async$d_,r)},
bh(a,b){return this.ls(a,b)},
fe(a){return this.bh(a,null)},
ls(a,b){var s=0,r=A.i(t.ks),q,p=this,o,n,m,l
var $async$bh=A.d(function(c,d){if(c===1)return A.e(d,r)
for(;;)switch(s){case 0:n=J
m=t.j
l=B.h
s=3
return A.a(A.lf(p.a.b,a,b),$async$bh)
case 3:o=n.zi(m.a(l.aI(d)),t.f)
q=new A.a8(o,A.DO(),o.$ti.h("a8<y.E,ar>"))
s=1
break
case 1:return A.f(q,r)}})
return A.h($async$bh,r)},
bY(a){return this.lk(a)},
lk(a){var s=0,r=A.i(t.H),q=this,p,o,n,m,l,k,j,i
var $async$bY=A.d(function(b,c){if(b===1)return A.e(c,r)
for(;;)switch(s){case 0:p=a instanceof A.fq
if(p){o=a.a
n=a.b}else{o=null
n=null}if(p){switch(o){case"DEBUG":p=B.p
break
case"INFO":p=B.m
break
default:p=B.i
break}q.a.f.o7(p,n)
s=2
break}p=a instanceof A.fP
m=p?a.a:null
if(p){p=q.a
p.z=m
p.Q.q(0,new A.aJ(m,null,null,null))
s=2
break}p={}
p.a=null
l=a instanceof A.fc
if(l)p.a=a.a
s=l?3:4
break
case 3:k=q.b.b0(new A.qf(p,q),t.J)
s=p.a?5:7
break
case 5:s=8
return A.a(k,$async$bY)
case 8:s=6
break
case 7:k.bb(new A.qg(q),new A.qh(q),t.P)
case 6:s=2
break
case 4:if(a instanceof A.f8){q.a.Q.q(0,new A.aJ(null,null,B.v,null))
s=2
break}s=a instanceof A.f_?9:10
break
case 9:p=q.a
s=11
return A.a(p.dU(),$async$bY)
case 11:if(!c){p.f.P(B.i,u.l,null,null)
p.Q.q(0,new A.aJ(null,null,new A.aU(u.l),null))}s=2
break
case 10:p=a instanceof A.fg
j=p?a.a:null
if(p){q.a.x.q(0,B.h.b8(j))
s=2
break}p=a instanceof A.fN
i=p?a.a:null
if(p)q.a.f.P(B.i,"Unknown instruction: "+A.q(i),null,null)
case 2:return A.f(null,r)}})
return A.h($async$bY,r)}}
A.qe.prototype={
$1(a){return A.bC(["name",a.a,"params",B.h.aI(a.b)],t.N,t.z)},
$S:70}
A.qk.prototype={
$1(a){return this.jT(a)},
jT(b5){var s=0,r=A.i(t.U),q,p=2,o=[],n=[],m=this,l,k,j,i,h,g,f,e,d,c,b,a,a0,a1,a2,a3,a4,a5,a6,a7,a8,a9,b0,b1,b2,b3,b4
var $async$$1=A.d(function(b6,b7){if(b6===1){o.push(b7)
s=p}for(;;)switch(s){case 0:b0=null
b1=null
p=4
b3=e=m.a
b4=J
s=7
return A.a(e.dT(),$async$$1)
case 7:b3,d=b4.a0(b7),c=t.Y,b=e.a.ch,a=A.p(b).h("ao<1>"),a0=t.o,a1=t.fu,a2=t.D,a3=t.h,a4=t.A
case 8:if(!d.l()){s=9
break}l=d.gp()
k=l
j=null
i=null
a5=k instanceof A.dN
if(a5){j=k.a
i=k.b}if(a5){b0=A.yq(A.u([e.lT(j,b5),new A.ao(b,a)],a1),a0)
if(i!=null){a5=$.o
a6=new A.a9(new A.l(a5,a2),a3)
a7=A.bp(a4)
a8=new A.hL(a6,a7,new A.a9(new A.l(a5,a2),a3))
a7.q(0,a6)
b1=a8
h=a8
e.cZ(i,h)}s=8
break}if(k instanceof A.dI){q=B.ah
n=[1]
s=5
break}g=null
a5=c.b(k)
if(a5)g=k
s=a5?10:11
break
case 10:s=12
return A.a(e.bY(g),$async$$1)
case 12:case 11:s=8
break
case 9:if(b0==null){q=B.ah
n=[1]
s=5
break}s=13
return A.a(e.aN(b0),$async$$1)
case 13:e=b7
q=e
n=[1]
s=5
break
n.push(6)
s=5
break
case 4:p=3
b2=o.pop()
f=A.E(b2)
e=m.a
if(!A.eJ(e.b,f))e.a.Q.q(0,new A.aJ(null,null,f,null))
throw b2
n.push(6)
s=5
break
case 3:n=[2]
case 5:p=2
e=b1
e=e==null?null:e.ar()
s=14
return A.a(e instanceof A.l?e:A.bK(e,t.H),$async$$1)
case 14:e=m.a
d=e.a.as
d.c=new A.a9(new A.l($.o,t.D),t.h)
d.a=B.D
d.b.q(0,B.D)
s=15
return A.a(e.d_(),$async$$1)
case 15:s=n.pop()
break
case 6:case 1:return A.f(q,r)
case 2:return A.e(o.at(-1),r)}})
return A.h($async$$1,r)},
$S:71}
A.qj.prototype={
$1(a){return A.d3(a,"seed",this.a)},
$S:72}
A.qi.prototype={
$1(a){return this.jS(a)},
jS(a){var $async$$1=A.d(function(b,c){switch(b){case 2:n=q
s=n.pop()
break
case 1:o.push(c)
s=p}for(;;)switch(s){case 0:s=3
q=[1]
return A.kz(A.xl(B.b7),$async$$1,r)
case 3:m=a.w
if(a.e.i(0,"content-type")==="application/vnd.powersync.bson-stream")m=new A.c8(A.E8(),m,t.jB)
else m=B.aX.bk(B.aE.bk(m))
s=4
q=[1]
return A.kz(A.By(new A.aK(A.E9(),m,m.$ti.h("aK<B.T,aR>"))),$async$$1,r)
case 4:s=5
q=[1]
return A.kz(A.xl(B.b8),$async$$1,r)
case 5:case 1:return A.kz(null,0,r)
case 2:return A.kz(o.at(-1),1,r)}})
var s=0,r=A.CQ($async$$1,t.o),q,p=2,o=[],n=[],m
return A.D9(r)},
$S:73}
A.qf.prototype={
$1(a){return this.b.c.a.c8(this.a.a,a)},
$S:26}
A.qg.prototype={
$1(a){var s=this.a
if((s.b.a.a.a&30)===0)s.a.ch.q(0,B.b0)},
$S:74}
A.qh.prototype={
$2(a,b){var s=this.a
if(!A.eJ(s.b,a))s.a.f.P(B.i,"Could not prefetch credentials",a,b)},
$S:7}
A.dK.prototype={
aE(){return"ConnectionEvent."+this.b},
$iaR:1}
A.cs.prototype={$iaR:1}
A.fR.prototype={$iaR:1}
A.fM.prototype={$iaR:1}
A.ff.prototype={$iaR:1}
A.f0.prototype={$iaR:1}
A.e1.prototype={
ap(a){return this.kd(a)},
kd(a){var s=0,r=A.i(t.n),q,p=this,o,n,m,l,k,j
var $async$ap=A.d(function(b,c){if(b===1)return A.e(c,r)
for(;;)switch(s){case 0:a.hi()
k=t.a
j=B.e
s=3
return A.a(new A.cN(A.wS(a.y,t.f4)).h2(),$async$ap)
case 3:o=k.a(j.gau(c))
n=p.b++
m=p.a.dC({r:0,i:n,u:a.b.j(0),m:a.a,h:B.h.b8(a.r),b:o})
a.cx.J(new A.o7(p,n))
s=4
return A.a(m,$async$ap)
case 4:l=c
n=A.BP(p,n).c
q=A.AN(new A.a4(n,A.p(n).h("a4<1>")),l.s,null,A.A0(l),!1,!0,null,a)
s=1
break
case 1:return A.f(q,r)}})
return A.h($async$ap,r)},
hf(a,b){this.a.y.postMessage({type:"abortHttpRequest",payload:{r:b,i:a}})}}
A.o7.prototype={
$0(){return this.a.hf(this.b,!1)},
$S:0}
A.ke.prototype={
kL(a,b){var s=this.c
s.f=s.d=this.gnq()
s.r=new A.rW(this)},
ea(){var s=0,r=A.i(t.H),q=1,p=[],o=[],n=this,m,l,k,j,i,h
var $async$ea=A.d(function(a,b){if(a===1){p.push(b)
s=q}for(;;)switch(s){case 0:n.d=!0
q=3
s=6
return A.a(n.a.a.eo(n.b),$async$ea)
case 6:m=b
j=n.c
if(m!=null)j.q(0,A.b3(m,0,null))
else j.n()
o.push(5)
s=4
break
case 3:q=2
h=p.pop()
l=A.E(h)
k=A.M(h)
j=n.c
j.af(l,k)
j.n()
o.push(5)
s=4
break
case 2:o=[1]
case 4:q=1
n.d=!1
n.iX()
s=o.pop()
break
case 5:return A.f(null,r)
case 1:return A.e(p.at(-1),r)}})
return A.h($async$ea,r)},
iX(){var s,r,q=!1
if(!this.d){s=this.c
r=s.b
if((r&1)!==0)if((r&4)===0){q=s.ga6().e
q=(q&4)===0}}if(q)this.ea()}}
A.rW.prototype={
$0(){var s=this.a
return s.a.hf(s.b,!0)},
$S:0}
A.v5.prototype={
$2(a,b){this.a.r.m(0,a,b)
return b},
$S:33}
A.vn.prototype={
n(){var s,r=this
if(!r.a){r.a=!0
s=r.c
if(s!=null)s.u()
r.iz(!1)}},
iz(a){var s,r=this.b
if((r.a.a&30)===0){if(a){s=this.c
if(s!=null)s.u()}r.L()}}}
A.p3.prototype={
lU(a,b,c,d,e){var s=this.a.cC(a,new A.p4(a))
s.or(e,b,c,d)
return s}}
A.p4.prototype={
$0(){return A.AT(this.a)},
$S:75}
A.ci.prototype={
kz(a,b){var s=this,r=A.B4(a,new A.lO(s))
s.a=r
r.c.a.J(s.goa())
s.d=$.cK().f5().O(new A.lP(s))},
fU(){var s=this,r=s.d
if(r!=null)r.u()
r=s.c
if(r!=null)r.e.q(0,new A.ho(s))
s.c=null}}
A.lO.prototype={
$3(a,b,c){return this.jD(a,b,c)},
jD(a3,a4,a5){var s=0,r=A.i(t.k0),q,p=this,o,n,m,l,k,j,i,h,g,f,e,d,c,b,a,a0,a1,a2
var $async$$3=A.d(function(a6,a7){if(a6===1)return A.e(a7,r)
for(;;)switch(s){case 0:case 3:switch(a3.a){case 1:s=5
break
case 3:s=6
break
case 2:s=7
break
case 7:s=8
break
default:s=9
break}break
case 5:A.P(a4)
o=p.a
n=o.a
n===$&&A.T()
m=a4.lockName
if(!n.f){n.f=!0
A.pT(m).o5(n.gaG(),t.H)}n=A.my(0,a4.crudThrottleTimeMs)
l=a4.retryDelayMs
A:{if(l==null){m=null
break A}m=A.my(0,l)
break A}k=a4.syncParamsEncoded
B:{if(k==null){j=null
break B}j=t.f.a(B.h.c5(k,null))
break B}i=a4.appMetadataEncoded
C:{if(i==null){h=null
break C}h=t.N
h=A.wv(t.ea.a(B.h.c5(i,null)),h,h)
break C}g=J.z(a4.customHttpClient,!0)?new A.lN(o):null
f=a4.checkpointModeRequestsDelay
D:{if(f==null){e=B.r
break D}e=new A.d6(A.my(f,0))
break D}d=a4.diagnostics
if(d==null)d=!1
c=a4.hasAuthenticator
if(c==null)c=!0
b=a4.hasUploader
if(b==null)b=!0
o.e=c?new A.nY(o.a):null
o.f=b?new A.iZ(o.a):null
a=a4.databaseName
a0=a4.schemaJson
a1=a4.subscriptions
a1=a1==null?null:A.x2(a1)
if(a1==null)a1=B.bt
o.c=o.b.lU(a,new A.fK(h,j,n,m,B.ao,null,g,e,d),a0,a1,o)
q=new A.N({},null)
s=1
break
case 6:o=p.a
n=o.c
if(n!=null)n.e.q(0,new A.h3(o))
o.c=null
q=new A.N({},null)
s=1
break
case 7:o=p.a
n=o.c
if(n!=null){m=A.x2(A.P(a4))
n.e.q(0,new A.h0(o,m))}q=new A.N({},null)
s=1
break
case 8:a2=A
s=10
return A.a(p.a.c.f.eq(),$async$$3)
case 10:q=new a2.N(a7.a,null)
s=1
break
case 9:throw A.b(A.C("Unexpected message type "+a3.j(0)))
case 4:case 1:return A.f(q,r)}})
return A.h($async$$3,r)},
$S:76}
A.lN.prototype={
$0(){var s=this.a.a
s===$&&A.T()
return new A.e1(s)},
$S:77}
A.lP.prototype={
$1(a){var s="["+a.d+"] "+a.a.a+": "+a.e.j(0)+": "+a.b,r=a.r
if(r!=null)s=s+"\n"+A.q(r)
r=a.w
if(r!=null)s=s+"\n"+r.j(0)
r=this.a.a
r===$&&A.T()
r.y.postMessage({type:"logEvent",payload:s.charCodeAt(0)==0?s:s})},
$S:43}
A.e9.prototype={
kE(a){var s=this.e
this.d.q(0,new A.a4(s,A.p(s).h("a4<1>")))
A.zX(new A.p1(this),t.P)},
cj(){var s=0,r=A.i(t.H),q=this,p,o,n
var $async$cj=A.d(function(a,b){if(a===1)return A.e(b,r)
for(;;)switch(s){case 0:n=$.cK()
n.P(B.m,"Remote database closed, finding a new client",null,null)
p=q.f
p=p==null?null:p.ar()
s=2
return A.a(p instanceof A.l?p:A.bK(p,t.H),$async$cj)
case 2:q.f=null
s=3
return A.a(q.eU(),$async$cj)
case 3:o=b
s=o==null?4:6
break
case 4:n.P(B.m,"No client remains",null,null)
s=5
break
case 6:s=7
return A.a(q.c1(o),$async$cj)
case 7:case 5:return A.f(null,r)}})
return A.h($async$cj,r)},
jm(){var s,r,q=this,p=q.y,o=A.Ac(p,A.a5(p).c)
p=q.x
s=A.wq(new A.bW(p,A.p(p).h("bW<2>")),t.E)
if(!B.aZ.bH(o,s)){$.cK().P(B.m,"Subscriptions across tabs have changed, checking whether a reconnect is necessary",null,null)
p=A.an(s,A.p(s).c)
q.y=p
r=q.f
if(r!=null){r.e=p
r=r.ch
if(r.d!=null)r.q(0,new A.ff(p))}}},
eU(){return this.kW()},
kW(){var s=0,r=A.i(t.gO),q,p=this,o,n,m,l,k,j,i,h,g
var $async$eU=A.d(function(a,b){if(a===1)return A.e(b,r)
for(;;)switch(s){case 0:j={}
i=p.x
h=A.p(i).h("b_<1>")
g=A.an(new A.b_(i,h),h.h("m.E"))
i=g.length
if(i===0){q=null
s=1
break}h=new A.l($.o,t.iB)
o=new A.a9(h,t.if)
j.a=i
for(n=t.P,m=0;m<g.length;g.length===i||(0,A.a6)(g),++m){l=g[m]
k=l.a
k===$&&A.T()
k.en().aK(new A.oX(j,o,l),n).oA(B.u,new A.oY(j,l,o))}q=h
s=1
break
case 1:return A.f(q,r)}})
return A.h($async$eU,r)},
c1(a){return this.m1(a)},
m1(a6){var s=0,r=A.i(t.H),q=this,p,o,n,m,l,k,j,i,h,g,f,e,d,c,b,a,a0,a1,a2,a3,a4,a5
var $async$c1=A.d(function(a7,a8){if(a7===1)return A.e(a8,r)
for(;;)switch(s){case 0:a5=$.cK()
a5.P(B.m,"Sync setup: Requesting database",null,null)
p=a6.a
p===$&&A.T()
s=2
return A.a(p.er(),$async$c1)
case 2:o=a8
a5.P(B.m,"Sync setup: Connecting to endpoint",null,null)
p=o.databasePort
s=3
return A.a(A.pX(new A.kb(o.databaseName,p,o.lockName)),$async$c1)
case 3:n=a8
a5.P(B.m,"Sync setup: Has database, starting sync!",null,null)
q.w=a6
p=t.P
n.a.c.a.aK(new A.oZ(a6),p)
m=A.u(["ps_crud"],t.s)
A.E0(new A.dn(t.hV))
l=n.d
k=A.AW(m).bk(l)
l=q.b.c
if(l==null)l=B.G
j=A.AX(k,l,new A.I(B.bC))
l=q.x
l=A.wq(new A.bW(l,A.p(l).h("bW<2>")),t.E)
l=A.an(l,A.p(l).c)
q.y=l
i=q.c
h=a6.e
g=a6.f
f=q.b
e=q.a
p=A.bG(null,null,null,null,!1,p)
d=t.N
c=A.c2(!1,d)
b=A.c2(!1,t.k4)
a=A.c2(!1,t.hi)
a0=$.o
a1=A.c2(!1,t.o)
a2=f.r
a2=a2==null?null:a2.$0()
if(a2==null){a6=$.o.i(0,B.bE)
a2=a6==null?null:t.dF.a(a6).$0()
if(a2==null)a2=new A.i_(A.u([],t.kG))}a3=A.pT("sync-"+e)
e=A.pT("crud-"+e)
d=A.bC(["X-User-Agent","powersync-dart-core/2.6.1 Dart (flutter-web)"],d,d)
a4=new A.oE(i,n,new A.nl(h,g),f,l,a5,j,p,c,a2,b,new A.ly(B.D,a,new A.a9(new A.l(a0,t.D),t.h)),a3,e,a1,d)
q.f=a4
new A.ao(b,A.p(b).h("ao<1>")).O(new A.p_(q))
new A.ao(c,A.p(c).h("ao<1>")).O(new A.p0(q))
a4.cN()
return A.f(null,r)}})
return A.h($async$c1,r)},
or(a,b,c,d){var s,r,q,p=a.e!=null,o=a.f!=null
for(s=this.x,s=new A.d_(s,s.r,s.e);s.l();){r=s.d
if(r===a)continue
q=r.e
r=r.f
if(p!==(q!=null)||o!==(r!=null))throw A.b(A.C("Different tabs connecting in different modes (download-only / upload-only / full) is not supported"))}this.e.q(0,new A.fV(a,b,c,d))}}
A.p1.prototype={
$0(){var s=0,r=A.i(t.P),q=1,p=[],o=[],n=this,m,l,k,j,i,h,g,f,e,d,c,b,a,a0,a1,a2,a3,a4,a5,a6,a7,a8,a9,b0,b1,b2,b3,b4,b5,b6,b7,b8,b9,c0,c1,c2,c3,c4,c5,c6,c7,c8
var $async$$0=A.d(function(c9,d0){if(c9===1){p.push(d0)
s=q}for(;;)switch(s){case 0:c6=n.a
c7=c6.d.a
c7===$&&A.T()
c7=new A.bN(A.bz(new A.a4(c7,A.p(c7).h("a4<1>")),"stream",t.K))
q=2
a6=c6.x,a7=t.D,a8=c6.r
case 5:s=7
return A.a(c7.l(),$async$$0)
case 7:if(!d0){s=6
break}m=c7.gp()
q=9
l=m
k=null
j=!1
i=null
h=!1
g=null
f=null
e=null
d=null
a9=l instanceof A.fV
if(a9){if(j)b0=k
else{j=!0
b1=l.a
k=b1
b0=b1}g=b0
f=l.b
e=l.c
if(h)b2=i
else{h=!0
b3=l.d
i=b3
b2=b3}d=b2}s=a9?13:14
break
case 13:a6.m(0,g,d)
c=null
b=null
a9=c6.b
b4=f
b5=b4.c
if(b5==null){b5=a9.c
if(b5==null)b5=B.G}b6=b4.d
if(b6==null){b6=a9.d
if(b6==null)b6=B.u}b7=b4.b
if(b7==null){b7=a9.b
if(b7==null)b7=B.K}b8=b4.e
b9=b4.f
if(b9==null)b9=a9.f!==!1
c0=b4.a
if(c0==null){c0=a9.a
if(c0==null)c0=B.L}c1=b4.r
if(c1==null)c1=a9.r
c2=b4.w
if(c2==null){c2=a9.w
if(c2==null)c2=B.r}b4=b4.x
c3=a9.b
c4=!0
if(B.x.bH(b7,c3==null?B.K:c3)){c3=a9.c
if(b5.D(0,c3==null?B.G:c3)){c3=a9.d
if(b6.D(0,c3==null?B.u:c3))if(b8===a9.e)if(b9===(a9.f!==!1)){c3=a9.a
if(B.x.bH(c0,c3==null?B.L:c3)){c3=a9.w
a9=!c2.D(0,c3==null?B.r:c3)||b4!==a9.x}else a9=c4}else a9=c4
else a9=c4
else a9=c4
c4=a9}}a=new A.N(new A.fK(c0,b7,b5,b6,b8,b9,c1,c2,b4),c4)
c=a.a
b=a.b
c6.b=c
c6.c=e
a9=c6.f
s=a9==null?15:17
break
case 15:s=18
return A.a(c6.c1(g),$async$$0)
case 18:s=16
break
case 17:s=b?19:21
break
case 19:a9.ar()
c6.f=null
s=22
return A.a(c6.c1(g),$async$$0)
case 22:s=20
break
case 21:c6.jm()
case 20:case 16:a9=g.a
a9===$&&A.T()
a9.y.postMessage({type:"notifySyncStatus",payload:a8})
s=12
break
case 14:a0=null
a9=l instanceof A.ho
if(a9){if(j)b0=k
else{j=!0
b1=l.a
k=b1
b0=b1}a0=b0}s=a9?23:24
break
case 23:a6.H(0,a0)
s=a6.a===0?25:27
break
case 25:a9=c6.f
a9=a9==null?null:a9.ar()
if(!(a9 instanceof A.l)){b4=new A.l($.o,a7)
b4.a=8
b4.c=a9
a9=b4}s=28
return A.a(a9,$async$$0)
case 28:c6.f=null
s=26
break
case 27:s=J.z(a0,c6.w)?29:30
break
case 29:s=31
return A.a(c6.cj(),$async$$0)
case 31:case 30:case 26:s=12
break
case 24:a1=null
a9=l instanceof A.h3
if(a9){if(j)b0=k
else{j=!0
b1=l.a
k=b1
b0=b1}a1=b0}s=a9?32:33
break
case 32:a6.H(0,a1)
a9=c6.f
a9=a9==null?null:a9.ar()
if(!(a9 instanceof A.l)){b4=new A.l($.o,a7)
b4.a=8
b4.c=a9
a9=b4}s=34
return A.a(a9,$async$$0)
case 34:c6.f=null
s=12
break
case 33:a2=null
a3=null
a9=l instanceof A.h0
if(a9){if(j)b0=k
else{j=!0
b1=l.a
k=b1
b0=b1}a2=b0
if(h)b2=i
else{h=!0
b3=l.b
i=b3
b2=b3}a3=b2}if(a9){a6.m(0,a2,a3)
c6.jm()}case 12:q=2
s=11
break
case 9:q=8
c8=p.pop()
a4=A.E(c8)
a5=A.M(c8)
a9=$.cK()
b4=A.q(m)
a9.P(B.i,"Error handling "+b4,a4,a5)
s=11
break
case 8:s=2
break
case 11:s=5
break
case 6:o.push(4)
s=3
break
case 2:o=[1]
case 3:q=1
s=35
return A.a(c7.u(),$async$$0)
case 35:s=o.pop()
break
case 4:return A.f(null,r)
case 1:return A.e(p.at(-1),r)}})
return A.h($async$$0,r)},
$S:34}
A.oX.prototype={
$1(a){var s;--this.a.a
s=this.b
if((s.a.a&30)===0)s.V(this.c)},
$S:8}
A.oY.prototype={
$0(){var s=this,r=s.a;--r.a
s.b.fU()
if(r.a===0&&(s.c.a.a&30)===0)s.c.V(null)},
$S:1}
A.oZ.prototype={
$1(a){$.cK().P(B.p,"Detected closed client",null,null)
this.a.fU()},
$S:8}
A.p_.prototype={
$1(a){var s,r,q,p,o,n,m=this
$.cK().P(B.p,"Broadcasting status update: "+a.j(0),null,null)
s={}
r=a.a
if(r!=null){q=B.h.b8(r.a)
m.a.r.core=q
s.core=q}p=a.b
if(p!=null){m.a.r.uploading=p
s.uploading=p}o=a.c
if(o!=null){o=A.wP(o)
m.a.r.downloadError=o
s.downloadError=o}o=a.d
if(o!=null){o=A.wP(o)
m.a.r.uploadError=o
s.uploadError=o}for(o=m.a.x,o=new A.d_(o,o.r,o.e);o.l();){n=o.d.a
n===$&&A.T()
n.y.postMessage({type:"notifySyncStatus",payload:s})}},
$S:80}
A.p0.prototype={
$1(a){var s,r
$.cK().P(B.p,"Broadcasting diagnostic event: "+a,null,null)
for(s=this.a.x,s=new A.d_(s,s.r,s.e);s.l();){r=s.d.a
r===$&&A.T()
r.y.postMessage({type:"handleDiagnostics",payload:a})}},
$S:81}
A.fV.prototype={$ibM:1}
A.ho.prototype={$ibM:1}
A.h3.prototype={$ibM:1}
A.h0.prototype={$ibM:1}
A.ad.prototype={
aE(){return"SyncWorkerMessageType."+this.b}}
A.pr.prototype={
$1(a){var s,r,q,p,o
t.c.a(a)
s=t.k.b(a)?a:new A.ae(a,A.a5(a).h("ae<1,j>"))
r=J.aa(s)
q=r.gk(s)===2
if(q){p=r.i(s,0)
o=r.i(s,1)}else{p=null
o=null}if(!q)throw A.b(A.C("Pattern matching error"))
return new A.k8(p,o)},
$S:82}
A.jy.prototype={
kG(a,b,c,d,e){var s=this,r=s.y
r.start()
s.w=null
s.r=A.aC(r,"message",new A.q3(s),!1,t.m)},
c2(a,b){return this.m3(a,b)},
m3(a,b){var s=0,r=A.i(t.H),q=1,p=[],o=this,n,m,l,k,j,i,h,g,f,e
var $async$c2=A.d(function(c,d){if(c===1){p.push(d)
s=q}for(;;)switch(s){case 0:q=3
n=null
m=null
g=b.$0()
s=6
return A.a(t.nK.b(g)?g:A.bK(g,t.iu),$async$c2)
case 6:l=d
n=l.a
m=l.b
k={type:"okResponse",payload:{requestId:a,payload:n}}
g=o.y
if(m!=null)g.postMessage(k,m)
else g.postMessage(k)
q=1
s=5
break
case 3:q=2
e=p.pop()
j=A.E(e)
i=null
h=j
A:{if(h instanceof A.ct){i=1
break A}if(h instanceof A.bA){i=2
break A}i=0
break A}o.y.postMessage({type:"errorResponse",payload:{requestId:a,recognizedType:i,errorMessage:J.bb(j)}})
s=5
break
case 2:s=1
break
case 5:return A.f(null,r)
case 1:return A.e(p.at(-1),r)}})
return A.h($async$c2,r)},
dM(){var s,r,q=this
if(q.e||(q.c.a.a&30)!==0)throw A.b(A.C("Channel has error, cannot send new requests"))
s=q.d++
r=new A.l($.o,t.ny)
q.a.m(0,s,new A.L(r,t.gW))
return new A.N(s,r)},
dN(a,b){var s=this.dM(),r=s.a
this.y.postMessage({type:a.b,payload:r})
this.hO(r,b)
return s.b},
i0(a){return this.dN(a,null)},
hO(a,b){if(b!=null)b.aK(new A.q2(this,a),t.P)},
en(){var s=0,r=A.i(t.H),q=this
var $async$en=A.d(function(a,b){if(a===1)return A.e(b,r)
for(;;)switch(s){case 0:s=2
return A.a(q.i0(B.O),$async$en)
case 2:return A.f(null,r)}})
return A.h($async$en,r)},
er(){var s=0,r=A.i(t.m),q,p=this,o
var $async$er=A.d(function(a,b){if(a===1)return A.e(b,r)
for(;;)switch(s){case 0:o=A
s=3
return A.a(p.i0(B.Q),$async$er)
case 3:q=o.P(b)
s=1
break
case 1:return A.f(q,r)}})
return A.h($async$er,r)},
cq(a){return this.mN(a)},
mN(a){var s=0,r=A.i(t.J),q,p=this,o,n
var $async$cq=A.d(function(b,c){if(b===1)return A.e(c,r)
for(;;)switch(s){case 0:n=A
s=3
return A.a(p.dN(B.T,a),$async$cq)
case 3:o=n.vy(c)
q=o==null?null:A.wO(o)
s=1
break
case 1:return A.f(q,r)}})
return A.h($async$cq,r)},
c8(a,b){return this.om(a,b)},
om(a,b){var s=0,r=A.i(t.J),q,p=this,o,n
var $async$c8=A.d(function(c,d){if(c===1)return A.e(d,r)
for(;;)switch(s){case 0:n=A
s=3
return A.a(p.dN(a?B.S:B.P,b),$async$c8)
case 3:o=n.vy(d)
q=o==null?null:A.wO(o)
s=1
break
case 1:return A.f(q,r)}})
return A.h($async$c8,r)},
eu(a){return this.oI(a)},
oI(a){var s=0,r=A.i(t.H),q=this
var $async$eu=A.d(function(b,c){if(b===1)return A.e(c,r)
for(;;)switch(s){case 0:s=2
return A.a(q.dN(B.R,a),$async$eu)
case 2:return A.f(null,r)}})
return A.h($async$eu,r)},
e8(a,b,c){return this.mO(a,b,c)},
mO(a,b,c){var s=0,r=A.i(t.T),q,p=this,o,n,m,l
var $async$e8=A.d(function(d,e){if(d===1)return A.e(e,r)
for(;;)switch(s){case 0:n=p.dM()
m=n.a
p.y.postMessage({type:"customCheckpointRequest",payload:{req:m,clientId:a,requestId:b}})
p.hO(m,c)
l=A
s=3
return A.a(n.b,$async$e8)
case 3:o=l.ky(e)
q=o==null?null:o
s=1
break
case 1:return A.f(q,r)}})
return A.h($async$e8,r)},
dC(a){return this.ke(a)},
ke(a){var s=0,r=A.i(t.m),q,p=this,o,n
var $async$dC=A.d(function(b,c){if(b===1)return A.e(c,r)
for(;;)switch(s){case 0:o=p.dM()
a.r=o.a
p.y.postMessage({type:"sendHttpRequest",payload:a},[a.b])
n=A
s=3
return A.a(o.b,$async$dC)
case 3:q=n.P(c)
s=1
break
case 1:return A.f(q,r)}})
return A.h($async$dC,r)},
eo(a){return this.oo(a)},
oo(a){var s=0,r=A.i(t.aC),q,p=this,o,n
var $async$eo=A.d(function(b,c){if(b===1)return A.e(c,r)
for(;;)switch(s){case 0:o=p.dM()
p.y.postMessage({type:"readResponseChunk",payload:{r:o.a,i:a}})
n=t.aC
s=3
return A.a(o.b,$async$eo)
case 3:q=n.a(c)
s=1
break
case 1:return A.f(q,r)}})
return A.h($async$eo,r)},
n(){var s=0,r=A.i(t.H),q=this,p,o,n
var $async$n=A.d(function(a,b){if(a===1)return A.e(b,r)
for(;;)switch(s){case 0:n=q.c
if((n.a.a&30)===0){p=q.r
if(p!=null)p.u()
q.y.close()
p=q.at
if(p!=null)p.pA()
for(p=q.a,p=new A.b0(p,p.r,p.e);p.l();)p.d.ac(B.aN)
for(p=q.b,o=new A.b0(p,p.r,p.e);o.l();)o.d.L()
p.aF(0)
n.L()}return A.f(null,r)}})
return A.h($async$n,r)}}
A.q3.prototype={
$1(a){return this.jR(a)},
jR(a0){var s=0,r=A.i(t.H),q,p=2,o=[],n=[],m=this,l,k,j,i,h,g,f,e,d,c,b,a
var $async$$1=A.d(function(a1,a2){if(a1===1){o.push(a2)
s=p}for(;;)A:switch(s){case 0:d=A.P(a0.data)
c=A.mB(B.bo,d.type)
b=m.a
a=b.as
a.P(B.p,"[in] "+A.q(c),null,null)
l=null
switch(c){case B.O:l=A.O(A.bx(d.payload))
q=b.c2(l,new A.pZ())
s=1
break A
case B.ap:l=A.P(d.payload).requestId
break
case B.az:l=A.P(d.payload).requestId
break
case B.Q:case B.aA:case B.T:case B.S:case B.P:case B.R:case B.aC:l=A.O(A.bx(d.payload))
break
case B.aB:l=A.O(A.P(d.payload).req)
break
case B.au:h=A.P(d.payload)
q=b.c2(h.r,new A.q_(b,h))
s=1
break A
case B.av:g=A.P(d.payload)
a=g.i
f=g.r
a=b.at.b.H(0,a)
if(a!=null)a.iz(f)
s=1
break A
case B.aw:h=A.P(d.payload)
q=b.c2(h.r,new A.q0(b,h))
s=1
break A
case B.ax:g=A.P(d.payload)
b.a.H(0,g.requestId).V(g.payload)
s=1
break A
case B.ay:g=A.P(d.payload)
a=g.recognizedType
switch(a==null?0:a){case 1:a=new A.ct("Request aborted by `abortTrigger`",null)
break
case 2:a=new A.bA("aborted over web channel")
break
default:a=g.errorMessage
break}b.a.H(0,g.requestId).ac(a)
s=1
break A
case B.ar:case B.as:b.Q.q(0,new A.N(c,d.payload))
s=1
break A
case B.at:a.P(B.m,"[Sync Worker]: "+A.ak(d.payload),null,null)
s=1
break A
case B.aq:b=b.b.H(0,A.O(A.bx(d.payload)))
if(b!=null)b.L()
s=1
break A}a=b.b
f=l
e=new A.a9(new A.l($.o,t.D),t.h)
a.m(0,f,e)
k=e
p=3
s=6
return A.a(b.c2(l,new A.q1(b,c,d,k)),$async$$1)
case 6:n.push(5)
s=4
break
case 3:n=[2]
case 4:p=2
j=a.H(0,l)
i=null
if(j!=null){i=j
i.L()}s=n.pop()
break
case 5:case 1:return A.f(q,r)
case 2:return A.e(o.at(-1),r)}})
return A.h($async$$1,r)},
$S:83}
A.pZ.prototype={
$0(){var s=0,r=A.i(t.lg),q
var $async$$0=A.d(function(a,b){if(a===1)return A.e(b,r)
for(;;)switch(s){case 0:q=B.ai
s=1
break
case 1:return A.f(q,r)}})
return A.h($async$$0,r)},
$S:84}
A.q_.prototype={
$0(){var s=0,r=A.i(t.iS),q,p=this,o
var $async$$0=A.d(function(a,b){if(a===1)return A.e(b,r)
for(;;)switch(s){case 0:o=A
s=3
return A.a(p.a.at.pB(p.b),$async$$0)
case 3:q=new o.N(b,null)
s=1
break
case 1:return A.f(q,r)}})
return A.h($async$$0,r)},
$S:85}
A.q0.prototype={
$0(){var s=0,r=A.i(t.jc),q,p=this,o,n
var $async$$0=A.d(function(a,b){if(a===1)return A.e(b,r)
for(;;)switch(s){case 0:s=3
return A.a(p.a.at.pC(p.b.i),$async$$0)
case 3:n=b
A:{if(n==null){o=B.ai
break A}o=new A.N(n,[n])
break A}q=o
s=1
break
case 1:return A.f(q,r)}})
return A.h($async$$0,r)},
$S:86}
A.q1.prototype={
$0(){var s=this
return s.a.z.$3(s.b,s.c.payload,s.d.a)},
$S:87}
A.q2.prototype={
$1(a){var s=this.a,r=this.b
if(s.a.F(r)&&(s.c.a.a&30)===0)s.y.postMessage({type:"abortRequest",payload:r})},
$S:8}
A.nY.prototype={}
A.iZ.prototype={
oH(a){return this.a.eu(a)}}
A.i3.prototype={
j(a){return"Worker communication channel closed"},
$iJ:1}
A.um.prototype={
$1(a){var s=A.P(a.data)
if(s.isForSyncWorker)A.zG(A.P(s.message),this.a)
else this.b.q(0,new v.G.MessageEvent("message",{data:s.message}))},
$S:2}
A.un.prototype={
$1(a){a.start()
A.aC(a,"message",this.a,!1,t.m)},
$S:2}
A.ul.prototype={
$1(a){var s,r=a.ports
r=J.a0(t.ip.b(r)?r:new A.ae(r,A.a5(r).h("ae<1,v>")))
s=this.a
while(r.l())s.$1(r.gp())},
$S:2}
A.r9.prototype={
n(){if($.z0())v.G.close()},
gmK(){return this.a},
gnS(){return this.b}}
A.nL.prototype={}
A.nN.prototype={
eI(){return this.a.eI()}}
A.oh.prototype={
gk(a){return this.c.length},
go_(){return this.b.length},
kB(a,b){var s,r,q,p,o,n,m,l,k
for(s=this.c,r=s.length,q=a.a,p=s.$flags|0,o=q.length,n=this.b,m=0;m<r;++m){l=q.charCodeAt(m)
p&2&&A.A(s)
s[m]=l
if(l===13){k=m+1
if(k>=o||q.charCodeAt(k)!==10)l=10}if(l===10)n.push(m+1)}},
cH(a){var s,r=this
if(a<0)throw A.b(A.ay("Offset may not be negative, was "+a+"."))
else if(a>r.c.length)throw A.b(A.ay("Offset "+a+u.D+r.gk(0)+"."))
s=r.b
if(a<B.c.gah(s))return-1
if(a>=B.c.gaP(s))return s.length-1
if(r.lt(a)){s=r.d
s.toString
return s}return r.d=r.kS(a)-1},
lt(a){var s,r,q=this.d
if(q==null)return!1
s=this.b
if(a<s[q])return!1
r=s.length
if(q>=r-1||a<s[q+1])return!0
if(q>=r-2||a<s[q+2]){this.d=q+1
return!0}return!1},
kS(a){var s,r,q=this.b,p=q.length-1
for(s=0;s<p;){r=s+B.b.U(p-s,2)
if(q[r]>a)p=r
else s=r+1}return p},
eG(a){var s,r,q=this
if(a<0)throw A.b(A.ay("Offset may not be negative, was "+a+"."))
else if(a>q.c.length)throw A.b(A.ay("Offset "+a+" must be not be greater than the number of characters in the file, "+q.gk(0)+"."))
s=q.cH(a)
r=q.b[s]
if(r>a)throw A.b(A.ay("Line "+s+" comes after offset "+a+"."))
return a-r},
dz(a){var s,r,q,p
if(a<0)throw A.b(A.ay("Line may not be negative, was "+a+"."))
else{s=this.b
r=s.length
if(a>=r)throw A.b(A.ay("Line "+a+" must be less than the number of lines in the file, "+this.go_()+"."))}q=s[a]
if(q<=this.c.length){p=a+1
s=p<r&&q>=s[p]}else s=!0
if(s)throw A.b(A.ay("Line "+a+" doesn't have 0 columns."))
return q}}
A.il.prototype={
gM(){return this.a.a},
gY(){return this.a.cH(this.b)},
ga8(){return this.a.eG(this.b)},
ga9(){return this.b}}
A.es.prototype={
gM(){return this.a.a},
gk(a){return this.c-this.b},
gG(){return A.uS(this.a,this.b)},
gC(){return A.uS(this.a,this.c)},
gag(){return A.bH(B.M.bR(this.a.c,this.b,this.c),0,null)},
gaH(){var s=this,r=s.a,q=s.c,p=r.cH(q)
if(r.eG(q)===0&&p!==0){if(q-s.b===0)return p===r.b.length-1?"":A.bH(B.M.bR(r.c,r.dz(p),r.dz(p+1)),0,null)}else q=p===r.b.length-1?r.c.length:r.dz(p+1)
return A.bH(B.M.bR(r.c,r.dz(r.cH(s.b)),q),0,null)},
a_(a,b){var s
if(!(b instanceof A.es))return this.kp(0,b)
s=B.b.a_(this.b,b.b)
return s===0?B.b.a_(this.c,b.c):s},
D(a,b){var s=this
if(b==null)return!1
if(!(b instanceof A.es))return s.ko(0,b)
return s.b===b.b&&s.c===b.c&&J.z(s.a.a,b.a.a)},
gv(a){return A.c_(this.b,this.c,this.a.a,B.d,B.d,B.d)},
$ic1:1}
A.mS.prototype={
nQ(){var s,r,q,p,o,n,m,l,k,j,i,h,g,f,e,d,c,b,a=this,a0=null,a1=a.a
a.iw(B.c.gah(a1).c)
s=a.e
r=A.b1(s,a0,!1,t.dd)
for(q=a.r,s=s!==0,p=a.b,o=0;o<a1.length;++o){n=a1[o]
if(o>0){m=a1[o-1]
l=n.c
if(!J.z(m.c,l)){a.dX("\u2575")
q.a+="\n"
a.iw(l)}else if(m.b+1!==n.b){a.mt("...")
q.a+="\n"}}for(l=n.d,k=A.a5(l).h("d7<1>"),j=new A.d7(l,k),j=new A.as(j,j.gk(0),k.h("as<X.E>")),k=k.h("X.E"),i=n.b,h=n.a;j.l();){g=j.d
if(g==null)g=k.a(g)
f=g.a
if(f.gG().gY()!==f.gC().gY()&&f.gG().gY()===i&&a.lu(B.a.t(h,0,f.gG().ga8()))){e=B.c.c7(r,a0)
if(e<0)A.r(A.H(A.q(r)+" contains no null elements.",a0))
r[e]=g}}a.ms(i)
q.a+=" "
a.mr(n,r)
if(s)q.a+=" "
d=B.c.nT(l,new A.nc())
c=d===-1?a0:l[d]
k=c!=null
if(k){j=c.a
g=j.gG().gY()===i?j.gG().ga8():0
a.mp(h,g,j.gC().gY()===i?j.gC().ga8():h.length,p)}else a.dZ(h)
q.a+="\n"
if(k)a.mq(n,c,r)
for(l=l.length,b=0;b<l;++b)continue}a.dX("\u2575")
a1=q.a
return a1.charCodeAt(0)==0?a1:a1},
iw(a){var s,r,q=this
if(!q.f||!t.R.b(a))q.dX("\u2577")
else{q.dX("\u250c")
q.aM(new A.n_(q),"\x1b[34m")
s=q.r
r=" "+$.w_().ji(a)
s.a+=r}q.r.a+="\n"},
dV(a,b,c){var s,r,q,p,o,n,m,l,k,j,i,h=this,g={}
g.a=!1
g.b=null
s=c==null
if(s)r=null
else r=h.b
for(q=b.length,p=h.b,s=!s,o=h.r,n=!1,m=0;m<q;++m){l=b[m]
k=l==null
j=k?null:l.a.gG().gY()
i=k?null:l.a.gC().gY()
if(s&&l===c){h.aM(new A.n6(h,j,a),r)
n=!0}else if(n)h.aM(new A.n7(h,l),r)
else if(k)if(g.a)h.aM(new A.n8(h),g.b)
else o.a+=" "
else h.aM(new A.n9(g,h,c,j,a,l,i),p)}},
mr(a,b){return this.dV(a,b,null)},
mp(a,b,c,d){var s=this
s.dZ(B.a.t(a,0,b))
s.aM(new A.n0(s,a,b,c),d)
s.dZ(B.a.t(a,c,a.length))},
mq(a,b,c){var s,r=this,q=r.b,p=b.a
if(p.gG().gY()===p.gC().gY()){r.ft()
p=r.r
p.a+=" "
r.dV(a,c,b)
if(c.length!==0)p.a+=" "
r.ix(b,c,r.aM(new A.n1(r,a,b),q))}else{s=a.b
if(p.gG().gY()===s){if(B.c.W(c,b))return
A.E3(c,b)
r.ft()
p=r.r
p.a+=" "
r.dV(a,c,b)
r.aM(new A.n2(r,a,b),q)
p.a+="\n"}else if(p.gC().gY()===s){p=p.gC().ga8()
if(p===a.a.length){A.yv(c,b)
return}r.ft()
r.r.a+=" "
r.dV(a,c,b)
r.ix(b,c,r.aM(new A.n3(r,!1,a,b),q))
A.yv(c,b)}}},
iv(a,b,c){var s=c?0:1,r=this.r
s=B.a.aL("\u2500",1+b+this.eZ(B.a.t(a.a,0,b+s))*3)
r.a=(r.a+=s)+"^"},
mo(a,b){return this.iv(a,b,!0)},
ix(a,b,c){this.r.a+="\n"
return},
dZ(a){var s,r,q,p
for(s=new A.bn(a),r=t.V,s=new A.as(s,s.gk(0),r.h("as<y.E>")),q=this.r,r=r.h("y.E");s.l();){p=s.d
if(p==null)p=r.a(p)
if(p===9)q.a+=B.a.aL(" ",4)
else{p=A.aQ(p)
q.a+=p}}},
dY(a,b,c){var s={}
s.a=c
if(b!=null)s.a=B.b.j(b+1)
this.aM(new A.na(s,this,a),"\x1b[34m")},
dX(a){return this.dY(a,null,null)},
mt(a){return this.dY(null,null,a)},
ms(a){return this.dY(null,a,null)},
ft(){return this.dY(null,null,null)},
eZ(a){var s,r,q,p
for(s=new A.bn(a),r=t.V,s=new A.as(s,s.gk(0),r.h("as<y.E>")),r=r.h("y.E"),q=0;s.l();){p=s.d
if((p==null?r.a(p):p)===9)++q}return q},
lu(a){var s,r,q
for(s=new A.bn(a),r=t.V,s=new A.as(s,s.gk(0),r.h("as<y.E>")),r=r.h("y.E");s.l();){q=s.d
if(q==null)q=r.a(q)
if(q!==32&&q!==9)return!1}return!0},
kY(a,b){var s,r=this.b!=null
if(r&&b!=null)this.r.a+=b
s=a.$0()
if(r&&b!=null)this.r.a+="\x1b[0m"
return s},
aM(a,b){return this.kY(a,b,t.z)}}
A.nb.prototype={
$0(){return this.a},
$S:89}
A.mU.prototype={
$1(a){var s=a.d
return new A.c6(s,new A.mT(),A.a5(s).h("c6<1>")).gk(0)},
$S:90}
A.mT.prototype={
$1(a){var s=a.a
return s.gG().gY()!==s.gC().gY()},
$S:22}
A.mV.prototype={
$1(a){return a.c},
$S:92}
A.mX.prototype={
$1(a){var s=a.a.gM()
return s==null?new A.k():s},
$S:93}
A.mY.prototype={
$2(a,b){return a.a.a_(0,b.a)},
$S:94}
A.mZ.prototype={
$1(a){var s,r,q,p,o,n,m,l,k,j,i,h,g,f,e,d=a.a,c=a.b,b=A.u([],t.dg)
for(s=J.bk(c),r=s.gA(c),q=t.g7;r.l();){p=r.gp().a
o=p.gaH()
n=A.u9(o,p.gag(),p.gG().ga8())
n.toString
m=B.a.e1("\n",B.a.t(o,0,n)).gk(0)
l=p.gG().gY()-m
for(p=o.split("\n"),n=p.length,k=0;k<n;++k){j=p[k]
if(b.length===0||l>B.c.gaP(b).b)b.push(new A.bv(j,l,d,A.u([],q)));++l}}i=A.u([],q)
for(r=b.length,h=i.$flags|0,g=0,k=0;k<b.length;b.length===r||(0,A.a6)(b),++k){j=b[k]
h&1&&A.A(i,16)
B.c.lX(i,new A.mW(j),!0)
f=i.length
for(q=s.aT(c,g),p=q.$ti,q=new A.as(q,q.gk(0),p.h("as<X.E>")),n=j.b,p=p.h("X.E");q.l();){e=q.d
if(e==null)e=p.a(e)
if(e.a.gG().gY()>n)break
i.push(e)}g+=i.length-f
B.c.a7(j.d,i)}return b},
$S:95}
A.mW.prototype={
$1(a){return a.a.gC().gY()<this.a.b},
$S:22}
A.nc.prototype={
$1(a){return!0},
$S:22}
A.n_.prototype={
$0(){this.a.r.a+=B.a.aL("\u2500",2)+">"
return null},
$S:0}
A.n6.prototype={
$0(){var s=this.a.r,r=this.b===this.c.b?"\u250c":"\u2514"
s.a+=r},
$S:1}
A.n7.prototype={
$0(){var s=this.a.r,r=this.b==null?"\u2500":"\u253c"
s.a+=r},
$S:1}
A.n8.prototype={
$0(){this.a.r.a+="\u2500"
return null},
$S:0}
A.n9.prototype={
$0(){var s,r,q=this,p=q.a,o=p.a?"\u253c":"\u2502"
if(q.c!=null)q.b.r.a+=o
else{s=q.e
r=s.b
if(q.d===r){s=q.b
s.aM(new A.n4(p,s),p.b)
p.a=!0
if(p.b==null)p.b=s.b}else{s=q.r===r&&q.f.a.gC().ga8()===s.a.length
r=q.b
if(s)r.r.a+="\u2514"
else r.aM(new A.n5(r,o),p.b)}}},
$S:1}
A.n4.prototype={
$0(){var s=this.b.r,r=this.a.a?"\u252c":"\u250c"
s.a+=r},
$S:1}
A.n5.prototype={
$0(){this.a.r.a+=this.b},
$S:1}
A.n0.prototype={
$0(){var s=this
return s.a.dZ(B.a.t(s.b,s.c,s.d))},
$S:0}
A.n1.prototype={
$0(){var s,r,q=this.a,p=q.r,o=p.a,n=this.c.a,m=n.gG().ga8(),l=n.gC().ga8()
n=this.b.a
s=q.eZ(B.a.t(n,0,m))
r=q.eZ(B.a.t(n,m,l))
m+=s*3
n=(p.a+=B.a.aL(" ",m))+B.a.aL("^",Math.max(l+(s+r)*3-m,1))
p.a=n
return n.length-o.length},
$S:30}
A.n2.prototype={
$0(){return this.a.mo(this.b,this.c.a.gG().ga8())},
$S:0}
A.n3.prototype={
$0(){var s=this,r=s.a,q=r.r,p=q.a
if(s.b)q.a=p+B.a.aL("\u2500",3)
else r.iv(s.c,Math.max(s.d.a.gC().ga8()-1,0),!1)
return q.a.length-p.length},
$S:30}
A.na.prototype={
$0(){var s=this.b,r=s.r,q=this.a.a
if(q==null)q=""
s=B.a.oj(q,s.d)
s=r.a+=s
q=this.c
r.a=s+(q==null?"\u2502":q)},
$S:1}
A.aP.prototype={
j(a){var s=this.a
s="primary "+(""+s.gG().gY()+":"+s.gG().ga8()+"-"+s.gC().gY()+":"+s.gC().ga8())
return s.charCodeAt(0)==0?s:s}}
A.ry.prototype={
$0(){var s,r,q,p,o=this.a
if(!(t.ol.b(o)&&A.u9(o.gaH(),o.gag(),o.gG().ga8())!=null)){s=A.j5(o.gG().ga9(),0,0,o.gM())
r=o.gC().ga9()
q=o.gM()
p=A.Dv(o.gag(),10)
o=A.oi(s,A.j5(r,A.xk(o.gag()),p,q),o.gag(),o.gag())}return A.Bu(A.Bw(A.Bv(o)))},
$S:97}
A.bv.prototype={
j(a){return""+this.b+': "'+this.a+'" ('+B.c.bp(this.d,", ")+")"}}
A.bs.prototype={
fD(a){var s=this.a
if(!J.z(s,a.gM()))throw A.b(A.H('Source URLs "'+A.q(s)+'" and "'+A.q(a.gM())+"\" don't match.",null))
return Math.abs(this.b-a.ga9())},
a_(a,b){var s=this.a
if(!J.z(s,b.gM()))throw A.b(A.H('Source URLs "'+A.q(s)+'" and "'+A.q(b.gM())+"\" don't match.",null))
return this.b-b.ga9()},
D(a,b){if(b==null)return!1
return t.hq.b(b)&&J.z(this.a,b.gM())&&this.b===b.ga9()},
gv(a){var s=this.a
s=s==null?null:s.gv(s)
if(s==null)s=0
return s+this.b},
j(a){var s=this,r=A.ue(s).j(0),q=s.a
return"<"+r+": "+s.b+" "+(A.q(q==null?"unknown source":q)+":"+(s.c+1)+":"+(s.d+1))+">"},
$ia7:1,
gM(){return this.a},
ga9(){return this.b},
gY(){return this.c},
ga8(){return this.d}}
A.j6.prototype={
fD(a){if(!J.z(this.a.a,a.gM()))throw A.b(A.H('Source URLs "'+A.q(this.gM())+'" and "'+A.q(a.gM())+"\" don't match.",null))
return Math.abs(this.b-a.ga9())},
a_(a,b){if(!J.z(this.a.a,b.gM()))throw A.b(A.H('Source URLs "'+A.q(this.gM())+'" and "'+A.q(b.gM())+"\" don't match.",null))
return this.b-b.ga9()},
D(a,b){if(b==null)return!1
return t.hq.b(b)&&J.z(this.a.a,b.gM())&&this.b===b.ga9()},
gv(a){var s=this.a.a
s=s==null?null:s.gv(s)
if(s==null)s=0
return s+this.b},
j(a){var s=A.ue(this).j(0),r=this.b,q=this.a,p=q.a
return"<"+s+": "+r+" "+(A.q(p==null?"unknown source":p)+":"+(q.cH(r)+1)+":"+(q.eG(r)+1))+">"},
$ia7:1,
$ibs:1}
A.j8.prototype={
kC(a,b,c){var s,r=this.b,q=this.a
if(!J.z(r.gM(),q.gM()))throw A.b(A.H('Source URLs "'+A.q(q.gM())+'" and  "'+A.q(r.gM())+"\" don't match.",null))
else if(r.ga9()<q.ga9())throw A.b(A.H("End "+r.j(0)+" must come after start "+q.j(0)+".",null))
else{s=this.c
if(s.length!==q.fD(r))throw A.b(A.H('Text "'+s+'" must be '+q.fD(r)+" characters long.",null))}},
gG(){return this.a},
gC(){return this.b},
gag(){return this.c}}
A.j9.prototype={
gjc(){return this.a},
j(a){var s,r,q,p=this.b,o="line "+(p.gG().gY()+1)+", column "+(p.gG().ga8()+1)
if(p.gM()!=null){s=p.gM()
r=$.w_()
s.toString
s=o+(" of "+r.ji(s))
o=s}o+=": "+this.a
q=p.nR(null)
p=q.length!==0?o+"\n"+q:o
return"Error on "+(p.charCodeAt(0)==0?p:p)},
$iJ:1}
A.e4.prototype={
ga9(){var s=this.b
s=A.uS(s.a,s.b)
return s.b},
$iaS:1,
gdD(){return this.c}}
A.e5.prototype={
gM(){return this.gG().gM()},
gk(a){return this.gC().ga9()-this.gG().ga9()},
a_(a,b){var s=this.gG().a_(0,b.gG())
return s===0?this.gC().a_(0,b.gC()):s},
nR(a){var s=this
if(!t.ol.b(s)&&s.gk(s)===0)return""
return A.zY(s,a).nQ()},
D(a,b){if(b==null)return!1
return b instanceof A.e5&&this.gG().D(0,b.gG())&&this.gC().D(0,b.gC())},
gv(a){return A.c_(this.gG(),this.gC(),B.d,B.d,B.d,B.d)},
j(a){var s=this
return"<"+A.ue(s).j(0)+": from "+s.gG().j(0)+" to "+s.gC().j(0)+' "'+s.gag()+'">'},
$ia7:1}
A.c1.prototype={
gaH(){return this.d}}
A.e6.prototype={
aE(){return"SqliteUpdateKind."+this.b}}
A.b5.prototype={
gv(a){return A.c_(this.a,this.b,this.c,B.d,B.d,B.d)},
D(a,b){if(b==null)return!1
return b instanceof A.b5&&b.a===this.a&&b.b===this.b&&b.c===this.c},
j(a){return"SqliteUpdate: "+this.a.j(0)+" on "+this.b+", rowid = "+this.c}}
A.d9.prototype={
j(a){var s,r,q=this,p=q.e
p=p==null?"":"while "+p+", "
p="SqliteException("+q.c+"): "+p+q.a
s=q.b
if(s!=null)p=p+", "+s
s=q.f
if(s!=null){r=q.d
r=r!=null?" (at position "+A.q(r)+"): ":": "
s=p+"\n  Causing statement"+r+s
p=q.r
p=p!=null?s+(", parameters: "+J.dE(p,new A.on(),t.N).bp(0,", ")):s}return p.charCodeAt(0)==0?p:p},
$iJ:1}
A.on.prototype={
$1(a){if(t.p.b(a))return"blob ("+a.length+" bytes)"
else return J.bb(a)},
$S:35}
A.me.prototype={
iu(){var s=this,r=s.d
return r==null?s.d=new A.cC(s,A.u([],t.fU),new A.mn(s),new A.mo(s),t.jy):r},
m5(){var s=this,r=s.e
return r==null?s.e=new A.cC(s,A.u([],t.lw),new A.mk(s),new A.ml(s),t.lU):r},
eX(){var s=this,r=s.f
return r==null?s.f=new A.cC(s,A.u([],t.lw),new A.mg(s),new A.mh(s),t.af):r},
n(){var s,r,q,p=this
if(p.r)return
p.r=!0
s=p.d
if(s!=null)s.n()
s=p.f
if(s!=null)s.n()
s=p.e
if(s!=null)s.n()
s=p.b
r=s.hg()
q=r!==0?A.vL(p.a,s,r,"closing database",null,null):null
if(q!=null)throw A.b(q)},
aY(a,b){var s,r,q
if(this.r)A.r(A.C("This database has already been closed"))
s=this.b
r=s.a
q=r.d2(B.o.av(a),1)
r=r.d
s=A.yf(r,"sqlite3_exec",[s.b,q,0,0,0])
r.dart_sqlite3_free(q)
if(s!==0)A.vS(this,s,"executing",a,b)},
lP(a,b,c,d,a0){var s,r,q,p,o,n,m,l,k,j,i,h,g,f,e=this
if(e.r)A.r(A.C("This database has already been closed"))
s=B.o.av(a)
r=e.b
q=r.a
p=q.fw(s)
o=q.d
n=o.dart_sqlite3_malloc(4)
o=o.dart_sqlite3_malloc(4)
m=new A.pJ(r,p,n,o)
l=A.u([],t.lE)
k=new A.mi(m,l)
for(r=s.length,q=q.b,j=0;j<r;j=g){i=m.hh(j,r-j,0)
n=i.b
if(n!==0){k.$0()
A.vS(e,n,"preparing statement",a,null)}n=q.buffer
h=B.b.U(n.byteLength,4)
g=new Int32Array(n,0,h)[B.b.a2(o,2)]-p
f=i.a
if(f!=null)l.push(new A.e8(f,e,new A.cF(!1).cP(s,j,g,!0)))
if(l.length===c){j=g
break}}if(b)while(j<r){i=m.hh(j,r-j,0)
n=q.buffer
h=B.b.U(n.byteLength,4)
j=new Int32Array(n,0,h)[B.b.a2(o,2)]-p
f=i.a
if(f!=null){l.push(new A.e8(f,e,""))
k.$0()
throw A.b(A.aW(a,"sql","Had an unexpected trailing statement."))}else if(i.b!==0){k.$0()
throw A.b(A.aW(a,"sql","Has trailing data after the first sql statement:"))}}m.n()
return l},
jh(a,b){var s=this.lP(a,b,1,!1,!0)
if(s.length===0)throw A.b(A.aW(a,"sql","Must contain an SQL statement."))
return B.c.gah(s)},
on(a){return this.jh(a,!1)}}
A.mn.prototype={
$0(){var s=this.a,r=s.b
r.a.iR(r.b,new A.mm(s))},
$S:0}
A.mm.prototype={
$3(a,b,c){var s=A.AM(a)
if(s==null)return
this.a.d.fC(new A.b5(s,b,c))},
$S:99}
A.mo.prototype={
$0(){var s=this.a.b
s.a.iR(s.b,null)
return null},
$S:0}
A.mk.prototype={
$0(){var s=this.a,r=s.b
r.a.iQ(r.b,new A.mj(s))
return null},
$S:0}
A.mj.prototype={
$0(){this.a.e.fC(null)},
$S:0}
A.ml.prototype={
$0(){var s=this.a.b
s.a.iQ(s.b,null)
return null},
$S:0}
A.mg.prototype={
$0(){var s=this.a,r=s.b
r.a.iP(r.b,new A.mf(s))
return null},
$S:0}
A.mf.prototype={
$0(){var s=this.a.f
s.fC(null)
return 0},
$S:30}
A.mh.prototype={
$0(){var s=this.a.b
s.a.iP(s.b,null)
return null},
$S:0}
A.mi.prototype={
$0(){var s,r,q,p,o,n
this.a.n()
for(s=this.b,r=s.length,q=0;q<s.length;s.length===r||(0,A.a6)(s),++q){p=s[q]
if(!p.r){p.r=!0
if(!p.f){o=p.a
o.c.d.sqlite3_reset(o.b)
p.f=!0}o=p.a
n=o.c
n.d.sqlite3_finalize(o.b)
n=n.w
if(n!=null){n=n.a
if(n!=null)n.unregister(o.d)}}}},
$S:0}
A.cC.prototype={
gbA(){var s=this.r
return s==null?this.r=this.hP(!1):s},
hP(a){return new A.bw(!0,new A.t6(this,a),this.$ti.h("bw<1>"))},
fC(a){var s,r,q,p,o,n,m
for(s=this.c,r=s.length,q=0;q<s.length;s.length===r||(0,A.a6)(s),++q){p=s[q]
o=p.a
if(p.b){n=o.b
if(n>=4)A.r(o.aq())
if((n&1)!==0)o.ga6().N(a)}else{n=o.b
if(n>=4)A.r(o.aq())
if((n&1)!==0)o.a1(a)
else if((n&3)===0){o=o.bW()
n=new A.bu(a)
m=o.c
if(m==null)o.b=o.c=n
else{m.sbs(n)
o.c=n}}}}},
n(){var s,r,q,p=this
for(s=p.c,r=s.length,q=0;q<s.length;s.length===r||(0,A.a6)(s),++q)s[q].a.n()
p.d=null
if(p.b){p.f.$0()
p.b=!1}}}
A.t6.prototype={
$1(a){var s,r,q=this.a
if(q.a.r){a.n()
return}s=this.b
r=new A.t7(q,a,s)
a.r=a.e=new A.t8(q,a,s)
a.f=r
r.$0()},
$S(){return this.a.$ti.h("~(bY<1>)")}}
A.t7.prototype={
$0(){var s=this.a,r=s.c,q=r.length
r.push(new A.hm(this.b,this.c))
if(q===0){s.e.$0()
s.b=!0}},
$S:0}
A.t8.prototype={
$0(){var s=this.a,r=s.c
B.c.H(r,new A.hm(this.b,this.c))
r=r.length
if(r===0&&!s.a.r){s.f.$0()
s.b=!1}},
$S:0}
A.oj.prototype={
j6(){var s=null,r=this.a.a.d.sqlite3_initialize()
if(r!==0)throw A.b(A.jd(s,s,r,"Error returned by sqlite3_initialize",s,s,s))},
of(a,b){var s,r,q,p,o,n,m,l,k,j
this.j6()
switch(2){case 2:break}s=this.a
r=s.a
q=r.d2(B.o.av(a),1)
p=r.d
o=p.dart_sqlite3_malloc(4)
n=r.d2(B.o.av(b),1)
m=p.sqlite3_open_v2(q,o,6,n)
l=A.bZ(r.b.buffer,0,null)[B.b.a2(o,2)]
p.dart_sqlite3_free(q)
p.dart_sqlite3_free(n)
p.dart_sqlite3_free(n)
o=new A.k()
k=new A.pC(r,l,o)
r=r.r
if(r!=null)r.iD(k,l,o)
if(m!==0){j=A.vL(s,k,m,"opening the database",null,null)
k.hg()
throw A.b(j)}p.sqlite3_extended_result_codes(l,1)
return new A.me(s,k,!1)}}
A.e8.prototype={
bv(a,b){A.vS(this.b,a,b,this.d,this.e)},
hJ(){var s,r=this,q=r.f=!1,p=r.a,o=p.b
p=p.c.d
do s=p.sqlite3_step(o)
while(s===100)
r.dn()
if(s!==0?s!==101:q)r.bv(s,"executing statement")},
kT(a){var s=this.a
s=s.c.d.sqlite3_bind_parameter_count(s.b)
if(0!==s)A.r(A.aW(a,"parameters","Expected "+A.q(s)+" parameters, got 0"))
return},
hs(a){A:{if(a instanceof A.ng){this.kT(a.a)
break A}if(a instanceof A.f6)a.a.$1(this)}},
dn(){if(!this.f){var s=this.a
s.c.d.sqlite3_reset(s.b)
this.f=!0}},
n(){var s,r,q=this
if(!q.r){q.r=!0
q.dn()
s=q.a
r=s.c
r.d.sqlite3_finalize(s.b)
r=r.w
if(r!=null)r.iT(s.d)}},
no(a){var s=this
if(s.r||s.b.r)A.r(A.C(u.f))
s.dn()
s.hs(a)
s.hJ()}}
A.io.prototype={
eA(a,b){return this.d.F(a)?1:0},
h9(a,b){this.d.H(0,a)},
ha(a){return new v.G.URL(a,"file:///").pathname},
cd(a,b){var s,r=a.a
if(r==null)r=A.wn(this.b,"/")
s=this.d
if(!s.F(r))if((b&4)!==0)s.m(0,r,new A.bd(new Uint8Array(0),0))
else throw A.b(A.ec(14))
return new A.eA(new A.jV(this,r,(b&8)!==0),0)},
hc(a){}}
A.jV.prototype={
jj(a,b){var s,r=this.a.d.i(0,this.b)
if(r==null||r.b<=b)return 0
s=Math.min(a.length,r.b-b)
B.e.R(a,0,s,J.cL(B.e.gau(r.a),0,r.b),b)
return s},
h8(){return this.d>=2?1:0},
eB(){if(this.c)this.a.d.H(0,this.b)},
du(){return this.a.d.i(0,this.b).b},
hb(a){this.d=a},
hd(a){},
dv(a){var s=this.a.d,r=this.b,q=s.i(0,r)
if(q==null){s.m(0,r,new A.bd(new Uint8Array(0),0))
s.i(0,r).sk(0,a)}else q.sk(0,a)},
he(a){this.d=a},
cG(a,b){var s,r=this.a.d,q=this.b,p=r.i(0,q)
if(p==null){p=new A.bd(new Uint8Array(0),0)
r.m(0,q,p)}s=b+a.length
if(s>p.b)p.sk(0,s)
p.aj(0,b,s,a)}}
A.ux.prototype={
$1(a){return a.length!==0},
$S:24}
A.lX.prototype={
kU(){var s,r,q,p,o=A.S(t.N,t.S)
for(s=this.a,r=s.length,q=0;q<s.length;s.length===r||(0,A.a6)(s),++q){p=s[q]
o.m(0,p,B.c.cz(s,p))}this.c=o}}
A.bE.prototype={
gA(a){return new A.kf(this)},
i(a,b){return new A.aT(this,A.nv(this.d[b],t.X))},
m(a,b,c){throw A.b(A.Q("Can't change rows from a result set"))},
gk(a){return this.d.length},
$ix:1,
$im:1,
$it:1}
A.aT.prototype={
i(a,b){var s
if(typeof b!="string"){if(A.hD(b))return this.b[b]
return null}s=this.a.c.i(0,b)
if(s==null)return null
return this.b[s]},
ga3(){return this.a.a},
$ia3:1}
A.kf.prototype={
gp(){var s=this.a
return new A.aT(s,A.nv(s.d[this.b],t.X))},
l(){return++this.b<this.a.d.length}}
A.kg.prototype={}
A.kh.prototype={}
A.ki.prototype={}
A.kj.prototype={}
A.nI.prototype={
aE(){return"OpenMode."+this.b}}
A.cS.prototype={}
A.ng.prototype={}
A.f6.prototype={}
A.c5.prototype={
j(a){return"VfsException("+this.a+")"},
$iJ:1}
A.fE.prototype={}
A.aB.prototype={}
A.hY.prototype={}
A.hX.prototype={
geC(){return 0},
jy(a,b){return 12},
geE(){return 4096},
eD(a,b){var s=this.jj(a,b),r=a.length
if(s<r){B.e.fG(a,s,r,0)
throw A.b(B.bW)}},
$iaO:1,
$ifT:1}
A.di.prototype={}
A.uF.prototype={
$0(){var s,r,q
for(s=this.a;!s.gE(0);){if(s.b===0)A.r(A.C("No such element"))
r=s.c
q=r.a
q.toString
q.fp(A.p(r).h("aG.E").a(r))
r.d.$0()}},
$S:0}
A.uD.prototype={
$1(a){var s=this.a,r=s.b
s.dL(s.c,new A.di(a),!1)
if(r===0)v.G.Promise.resolve().then(this.b)},
$S:9}
A.uE.prototype={
$4(a,b,c,d){this.a.$1(c.e3(d))},
$S:101}
A.pH.prototype={}
A.pC.prototype={
hg(){var s=this.a,r=s.r
if(r!=null)r.iT(this.c)
return s.d.sqlite3_close_v2(this.b)}}
A.pJ.prototype={
n(){var s=this,r=s.a.a.d
r.dart_sqlite3_free(s.b)
r.dart_sqlite3_free(s.c)
r.dart_sqlite3_free(s.d)},
hh(a,b,c){var s,r,q=this,p=q.a,o=p.a,n=q.c
p=A.yf(o.d,"sqlite3_prepare_v3",[p.b,q.b+a,b,c,n,q.d])
s=A.bZ(o.b.buffer,0,null)[B.b.a2(n,2)]
if(s===0)r=null
else{n=new A.k()
r=new A.pI(s,o,n)
o=o.w
if(o!=null)o.iD(r,s,n)}return new A.k9(r,p)}}
A.pI.prototype={}
A.dg.prototype={}
A.cx.prototype={}
A.ee.prototype={
sk(a,b){throw A.b(A.Q("Setting length in WasmValueList"))},
i(a,b){A.bZ(this.a.b.buffer,0,null)
B.b.a2(this.c+b*4,2)
return new A.cx()},
m(a,b,c){throw A.b(A.Q("Setting element in WasmValueList"))},
gk(a){return this.b}}
A.i8.prototype={
o9(a){var s=this.b
s===$&&A.T()
A.uA("[sqlite3] "+A.eh(s,a))},
o4(a,b){var s,r,q,p=A.O(v.G.Number(a))*1000
if(p<-864e13||p>864e13)A.r(A.ab(p,-864e13,864e13,"millisecondsSinceEpoch",null))
s=new A.bR(p,0,!1)
r=this.b
r===$&&A.T()
q=A.Am(r.buffer,b,8)
q.$flags&2&&A.A(q)
q[0]=A.wI(s)
q[1]=A.wG(s)
q[2]=A.wF(s)
q[3]=A.wE(s)
q[4]=A.wH(s)-1
q[5]=A.wJ(s)-1900
q[6]=B.b.aS(A.At(s),7)},
pd(a,b,c,d,e){var s,r,q,p,o,n,m,l,k=null,j=this.b
j===$&&A.T()
s=new A.fE(A.ve(j,b,k))
try{r=a.cd(s,d)
if(e!==0){p=r.b
o=A.bZ(j.buffer,0,k)
n=B.b.a2(e,2)
o.$flags&2&&A.A(o)
o[n]=p}p=A.bZ(j.buffer,0,k)
o=B.b.a2(c,2)
p.$flags&2&&A.A(p)
p[o]=0
m=r.a
return m}catch(l){p=A.E(l)
if(p instanceof A.c5){q=p
p=q.a
j=A.bZ(j.buffer,0,k)
o=B.b.a2(c,2)
j.$flags&2&&A.A(j)
j[o]=p}else{j=j.buffer
j=A.bZ(j,0,k)
p=B.b.a2(c,2)
j.$flags&2&&A.A(j)
j[p]=1}}return k},
oZ(a,b,c){var s=this.b
s===$&&A.T()
return A.b9(new A.m1(a,A.eh(s,b),c))},
oR(a,b,c,d){var s=this.b
s===$&&A.T()
return A.b9(new A.lZ(this,a,A.eh(s,b),c,d))},
p9(a,b,c,d){var s=this.b
s===$&&A.T()
return A.b9(new A.m3(this,a,A.eh(s,b),c,d))},
pf(a,b,c){return A.b9(new A.m5(this,c,b,a))},
pk(a,b){return A.b9(new A.m7(a,b))},
oX(a,b){var s,r=Date.now(),q=this.b
q===$&&A.T()
s=v.G.BigInt(r)
A.uY(A.Ak(q.buffer,0,null),"setBigInt64",b,s,!0,null)
return 0},
oV(a){return A.b9(new A.m0(a))},
ph(a,b,c,d){return A.b9(new A.m6(this,a,b,c,d))},
ps(a,b,c,d){return A.b9(new A.mb(this,a,b,c,d))},
po(a,b){return A.b9(new A.m9(a,b))},
pm(a,b){return A.b9(new A.m8(a,b))},
p7(a,b){return A.b9(new A.m2(this,a,b))},
pb(a,b){return A.b9(new A.m4(a,b))},
pq(a,b){return A.b9(new A.ma(a,b))},
oT(a,b){return A.b9(new A.m_(this,a,b))},
p_(a){return a.geC()},
p5(a,b,c){if(t.j2.b(a))return a.jy(b,c)
return 12},
pi(a){if(t.j2.b(a))return a.geE()
return 4096},
n3(a){a.$0()},
mZ(a){return a.$0()},
n1(a,b,c,d,e){var s=this.b
s===$&&A.T()
a.$3(b,A.eh(s,d),A.O(v.G.Number(e)))},
n9(a,b,c,d){var s=a.gpE(),r=this.a
r===$&&A.T()
s.$2(new A.dg(),new A.ee(r,c,d))},
nd(a,b,c,d){var s=a.gpG(),r=this.a
r===$&&A.T()
s.$2(new A.dg(),new A.ee(r,c,d))},
nb(a,b,c,d){var s=a.gpF(),r=this.a
r===$&&A.T()
s.$2(new A.dg(),new A.ee(r,c,d))},
nf(a,b){var s=a.gpH()
this.a===$&&A.T()
s.$1(new A.dg())},
n7(a,b){var s=a.gpD()
this.a===$&&A.T()
s.$1(new A.dg())},
n5(a,b,c,d,e){var s,r,q=this.b
q===$&&A.T()
s=A.ve(q,c,b)
r=A.ve(q,e,d)
return a.gpw().$2(s,r)},
mX(a,b){return a.$1(b)},
mV(a,b){return a.gpy().$1(b)},
mT(a,b,c){return a.gpx().$2(b,c)}}
A.m1.prototype={
$0(){return this.a.h9(this.b,this.c)},
$S:0}
A.lZ.prototype={
$0(){var s,r=this,q=r.b.eA(r.c,r.d),p=r.a.b
p===$&&A.T()
p=A.bZ(p.buffer,0,null)
s=B.b.a2(r.e,2)
p.$flags&2&&A.A(p)
p[s]=q},
$S:0}
A.m3.prototype={
$0(){var s,r,q=this,p=B.o.av(q.b.ha(q.c)),o=p.length
if(o>q.d)throw A.b(A.ec(14))
s=q.a.b
s===$&&A.T()
s=A.b3(s.buffer,0,null)
r=q.e
B.e.cg(s,r,p)
s.$flags&2&&A.A(s)
s[r+o]=0},
$S:0}
A.m5.prototype={
$0(){var s,r=this,q=r.a.b
q===$&&A.T()
s=A.b3(q.buffer,r.b,r.c)
q=r.d
if(q!=null)A.w6(s,q.b)
else return A.w6(s,null)},
$S:0}
A.m7.prototype={
$0(){this.a.hc(A.my(this.b,0))},
$S:0}
A.m0.prototype={
$0(){return this.a.eB()},
$S:0}
A.m6.prototype={
$0(){var s=this,r=s.a.b
r===$&&A.T()
s.b.eD(A.b3(r.buffer,s.c,s.d),A.O(v.G.Number(s.e)))},
$S:0}
A.mb.prototype={
$0(){var s=this,r=s.a.b
r===$&&A.T()
s.b.cG(A.b3(r.buffer,s.c,s.d),A.O(v.G.Number(s.e)))},
$S:0}
A.m9.prototype={
$0(){return this.a.dv(A.O(v.G.Number(this.b)))},
$S:0}
A.m8.prototype={
$0(){return this.a.hd(this.b)},
$S:0}
A.m2.prototype={
$0(){var s,r=this.b.du(),q=this.a.b
q===$&&A.T()
q=A.bZ(q.buffer,0,null)
s=B.b.a2(this.c,2)
q.$flags&2&&A.A(q)
q[s]=r},
$S:0}
A.m4.prototype={
$0(){return this.a.hb(this.b)},
$S:0}
A.ma.prototype={
$0(){return this.a.he(this.b)},
$S:0}
A.m_.prototype={
$0(){var s,r=this.b.h8(),q=this.a.b
q===$&&A.T()
q=A.bZ(q.buffer,0,null)
s=B.b.a2(this.c,2)
q.$flags&2&&A.A(q)
q[s]=r},
$S:0}
A.eV.prototype={
B(a,b,c,d){var s,r=null,q={},p=A.P(A.uY(this.a,v.G.Symbol.asyncIterator,r,r,r,r)),o=A.bG(r,r,r,r,!0,this.$ti.c)
q.a=null
s=new A.kW(q,this,p,o)
o.d=s
o.f=new A.kX(q,o,s)
return new A.a4(o,A.p(o).h("a4<1>")).B(a,b,c,d)},
O(a){return this.B(a,null,null,null)},
az(a,b,c){return this.B(a,null,b,c)},
bq(a,b,c){return this.B(a,b,c,null)}}
A.kW.prototype={
$0(){var s,r=this,q=r.c.next(),p=r.a
p.a=q
s=r.d
A.aq(q,t.m).bb(new A.kY(p,r.b,s,r),s.gfu(),t.P)},
$S:0}
A.kY.prototype={
$1(a){var s,r,q=this,p=a.done
if(p==null)p=null
s=a.value
r=q.c
if(p===!0){r.n()
q.a.a=null}else{r.q(0,s==null?q.b.$ti.c.a(s):s)
q.a.a=null
p=r.b
if(!((p&1)!==0?(r.ga6().e&4)!==0:(p&2)===0))q.d.$0()}},
$S:11}
A.kX.prototype={
$0(){var s,r
if(this.a.a==null){s=this.b
r=s.b
s=!((r&1)!==0?(s.ga6().e&4)!==0:(r&2)===0)}else s=!1
if(s)this.c.$0()},
$S:0}
A.dm.prototype={
u(){var s=0,r=A.i(t.H),q=this,p
var $async$u=A.d(function(a,b){if(a===1)return A.e(b,r)
for(;;)switch(s){case 0:p=q.b
if(p!=null)p.u()
p=q.c
if(p!=null)p.u()
q.c=q.b=null
return A.f(null,r)}})
return A.h($async$u,r)},
gp(){var s=this.a
return s==null?A.r(A.C("Await moveNext() first")):s},
l(){var s,r,q,p=this,o=p.a
if(o!=null)o.continue()
o=new A.l($.o,t.B)
s=new A.L(o,t.ex)
r=p.d
q=t.m
p.b=A.aC(r,"success",new A.r1(p,s),!1,q)
p.c=A.aC(r,"error",new A.r2(p,s),!1,q)
return o}}
A.r1.prototype={
$1(a){var s,r=this.a
r.u()
s=r.$ti.h("1?").a(r.d.result)
r.a=s
this.b.V(s!=null)},
$S:2}
A.r2.prototype={
$1(a){var s=this.a
s.u()
s=s.d.error
if(s==null)s=a
this.b.ac(s)},
$S:2}
A.lF.prototype={
$1(a){this.a.V(this.c.a(this.b.result))},
$S:2}
A.lG.prototype={
$1(a){var s=this.b.error
if(s==null)s=a
this.a.ac(s)},
$S:2}
A.lK.prototype={
$1(a){this.a.V(this.c.a(this.b.result))},
$S:2}
A.lL.prototype={
$1(a){var s=this.b.error
if(s==null)s=a
this.a.ac(s)},
$S:2}
A.lM.prototype={
$1(a){this.a.ac(new A.aU("IndexedDB open blocked"))},
$S:2}
A.mD.prototype={
$1(a){return A.P(a[1])},
$S:122}
A.pD.prototype={
mM(){var s={}
s.dart=new A.pE(this).$0()
return s},
ei(a){return this.o0(a)},
o0(a){var s=0,r=A.i(t.m),q,p=this,o,n
var $async$ei=A.d(function(b,c){if(b===1)return A.e(c,r)
for(;;)switch(s){case 0:s=3
return A.a(A.aq(v.G.WebAssembly.instantiateStreaming(a,p.mM()),t.m),$async$ei)
case 3:o=c
n=o.instance.exports
if("_initialize" in n)t.g.a(n._initialize).call()
q=o.instance
s=1
break
case 1:return A.f(q,r)}})
return A.h($async$ei,r)}}
A.pE.prototype={
$0(){var s=this.a.a,r=A.P(v.G.Object),q=A.P(r.create.apply(r,[null]))
q.error_log=A.by(s.go8())
q.localtime=A.b7(s.go3())
q.xOpen=A.vD(s.gpc())
q.xDelete=A.kB(s.goY())
q.xAccess=A.eK(s.goQ())
q.xFullPathname=A.eK(s.gp8())
q.xRandomness=A.kB(s.gpe())
q.xSleep=A.b7(s.gpj())
q.xCurrentTimeInt64=A.b7(s.goW())
q.xClose=A.by(s.goU())
q.xRead=A.eK(s.gpg())
q.xWrite=A.eK(s.gpr())
q.xTruncate=A.b7(s.gpn())
q.xSync=A.b7(s.gpl())
q.xFileSize=A.b7(s.gp6())
q.xLock=A.b7(s.gpa())
q.xUnlock=A.b7(s.gpp())
q.xCheckReservedLock=A.b7(s.goS())
q.xDeviceCharacteristics=A.by(s.geC())
q.xFileControl=A.kB(s.gp0())
q.xSectorSize=A.by(s.geE())
q["dispatch_()v"]=A.by(s.gn2())
q["dispatch_()i"]=A.by(s.gmY())
q.dispatch_update=A.vD(s.gn0())
q.dispatch_xFunc=A.eK(s.gn8())
q.dispatch_xStep=A.eK(s.gnc())
q.dispatch_xInverse=A.eK(s.gna())
q.dispatch_xValue=A.b7(s.gne())
q.dispatch_xFinal=A.b7(s.gn6())
q.dispatch_compare=A.vD(s.gn4())
q.dispatch_busy=A.b7(s.gmW())
q.changeset_apply_filter=A.b7(s.gmU())
q.changeset_apply_conflict=A.kB(s.gmS())
return q},
$S:20}
A.ed.prototype={}
A.l2.prototype={
el(){var s=0,r=A.i(t.H),q=this,p,o
var $async$el=A.d(function(a,b){if(a===1)return A.e(b,r)
for(;;)switch(s){case 0:p=new A.l($.o,t.a7)
o=v.G.indexedDB.open(q.b,1)
o.onupgradeneeded=A.by(new A.l5(o))
new A.L(p,t.h1).V(A.zF(o,t.m))
s=2
return A.a(p,$async$el)
case 2:q.a=b
return A.f(null,r)}})
return A.h($async$el,r)},
cp(a,b){return this.m6(a,b)},
m6(a,b){var s=0,r=A.i(t.H),q=this,p,o,n
var $async$cp=A.d(function(c,d){if(c===1)return A.e(d,r)
for(;;)switch(s){case 0:n=q.a
n.toString
p=n.transaction($.za(),b)
o=A.Bx(p)
s=2
return A.a(A.E5(new A.l4(a,o,p),t.mj),$async$cp)
case 2:s=3
return A.a(o.b.a,$async$cp)
case 3:if(o.c){n=q.a
if(n!=null)n.close()
q.a=null}return A.f(null,r)}})
return A.h($async$cp,r)},
lN(a){return this.cp(new A.l3(a),"readwrite")}}
A.l5.prototype={
$1(a){var s=A.P(this.a.result)
if(J.z(a.oldVersion,0)){s.createObjectStore("files",{autoIncrement:!0}).createIndex("fileName","name",{unique:!0})
s.createObjectStore("blocks")}},
$S:11}
A.l4.prototype={
$0(){var s=0,r=A.i(t.P),q=1,p=[],o=this,n,m
var $async$$0=A.d(function(a,b){if(a===1){p.push(b)
s=q}for(;;)switch(s){case 0:q=3
s=6
return A.a(o.a.$1(o.b),$async$$0)
case 6:q=1
s=5
break
case 3:q=2
m=p.pop()
o.c.abort()
throw m
s=5
break
case 2:s=1
break
case 5:o.c.commit()
return A.f(null,r)
case 1:return A.e(p.at(-1),r)}})
return A.h($async$$0,r)},
$S:34}
A.l3.prototype={
$1(a){return this.jz(a)},
jz(a){var s=0,r=A.i(t.H),q=this,p,o,n
var $async$$1=A.d(function(b,c){if(b===1)return A.e(c,r)
for(;;)switch(s){case 0:p=q.a,o=p.length,n=0
case 2:if(!(n<p.length)){s=4
break}s=5
return A.a(p[n].an(a),$async$$1)
case 5:case 3:p.length===o||(0,A.a6)(p),++n
s=2
break
case 4:return A.f(null,r)}})
return A.h($async$$1,r)},
$S:16}
A.h9.prototype={
kJ(a){var s=A.tJ(new A.rB(this)),r=this.a
r.oncomplete=s
r.onabort=s
r.onerror=A.tJ(new A.rC(this))},
fj(a,b,c){var s=t.gk
return v.G.IDBKeyRange.bound(A.u([a,c],s),A.u([a,b],s))},
lR(a){return this.fj(a,9007199254740992,0)},
lS(a,b){return this.fj(a,9007199254740992,b)},
eh(){var s=0,r=A.i(t.dV),q,p=this,o,n,m,l,k
var $async$eh=A.d(function(a,b){if(a===1)return A.e(b,r)
for(;;)switch(s){case 0:l=A.S(t.N,t.S)
k=new A.dm(p.d.index("fileName").openKeyCursor(),t.Q)
case 3:s=5
return A.a(k.l(),$async$eh)
case 5:if(!b){s=4
break}o=k.a
if(o==null)o=A.r(A.C("Await moveNext() first"))
n=o.key
n.toString
A.ak(n)
m=o.primaryKey
m.toString
l.m(0,n,A.O(A.bx(m)))
s=3
break
case 4:q=l
s=1
break
case 1:return A.f(q,r)}})
return A.h($async$eh,r)},
eb(a){return this.nr(a)},
nr(a){var s=0,r=A.i(t.I),q,p=this,o
var $async$eb=A.d(function(b,c){if(b===1)return A.e(c,r)
for(;;)switch(s){case 0:o=A
s=3
return A.a(A.bB(p.d.index("fileName").getKey(a),t.i),$async$eb)
case 3:q=o.O(c)
s=1
break
case 1:return A.f(q,r)}})
return A.h($async$eb,r)},
fk(a){return A.bB(this.d.get(a),t.mU).aK(new A.rA(a),t.m)},
cM(a,b){return this.kh(a,b)},
kh(a,b){var s=0,r=A.i(t.oR),q,p=this,o,n,m,l,k,j,i,h,g,f,e
var $async$cM=A.d(function(c,d){if(c===1)return A.e(d,r)
for(;;)switch(s){case 0:s=3
return A.a(p.fk(a),$async$cM)
case 3:h=d
g=h.length
f=new A.bd(new Uint8Array(g),g)
e=new A.dm(p.e.openCursor(p.lR(a)),t.Q)
g=t.a,o=v.G,n=t.c,m=t.H
case 4:s=6
return A.a(e.l(),$async$cM)
case 6:if(!d){s=5
break}l=e.a
if(l==null)l=A.r(A.C("Await moveNext() first"))
k=n.a(l.key)
j=A.O(A.bx(k[1]))
if(j>=h.length){s=5
break}i=new A.rD(f,j,Math.min(4096,h.length-j))
if(l.value instanceof o.Blob)b.push(A.nX(A.P(l.value)).aK(i,m))
else i.$1(g.a(l.value))
s=4
break
case 5:q=f
s=1
break
case 1:return A.f(q,r)}})
return A.h($async$cM,r)},
e7(a){return this.mL(a)},
mL(a){var s=0,r=A.i(t.S),q,p=this,o
var $async$e7=A.d(function(b,c){if(b===1)return A.e(c,r)
for(;;)switch(s){case 0:if((p.b.a.a&30)!==0)A.r(A.C("IDB transaction already completed"))
o=A
s=3
return A.a(A.bB(p.d.put({name:a,length:0}),t.i),$async$e7)
case 3:q=o.O(c)
s=1
break
case 1:return A.f(q,r)}})
return A.h($async$e7,r)},
cc(a,b){return this.oL(a,b)},
oL(a,b){var s=0,r=A.i(t.H),q=this,p,o,n,m,l
var $async$cc=A.d(function(c,d){if(c===1)return A.e(d,r)
for(;;)switch(s){case 0:if((q.b.a.a&30)!==0)A.r(A.C("IDB transaction already completed"))
s=2
return A.a(q.fk(a),$async$cc)
case 2:p=d
o=b.b
n=A.p(o).h("b_<1>")
m=A.an(new A.b_(o,n),n.h("m.E"))
B.c.kg(m)
s=3
return A.a(A.mO(new A.a8(m,new A.rE(new A.rF(q,a),b),A.a5(m).h("a8<1,n<~>>")),t.H),$async$cc)
case 3:s=b.c!==p.length?4:5
break
case 4:l=new A.dm(q.d.openCursor(a),t.Q)
s=6
return A.a(l.l(),$async$cc)
case 6:s=7
return A.a(A.bB(l.gp().update({name:p.name,length:b.c}),t.X),$async$cc)
case 7:case 5:return A.f(null,r)}})
return A.h($async$cc,r)},
cb(a,b,c){return this.oC(0,b,c)},
oC(a,b,c){var s=0,r=A.i(t.H),q=this,p,o
var $async$cb=A.d(function(d,e){if(d===1)return A.e(e,r)
for(;;)switch(s){case 0:if((q.b.a.a&30)!==0)A.r(A.C("IDB transaction already completed"))
s=2
return A.a(q.fk(b),$async$cb)
case 2:p=e
s=p.length>c?3:4
break
case 3:s=5
return A.a(A.bB(q.e.delete(q.lS(b,B.b.U(c,4096)*4096)),t.X),$async$cb)
case 5:case 4:o=new A.dm(q.d.openCursor(b),t.Q)
s=6
return A.a(o.l(),$async$cb)
case 6:s=7
return A.a(A.bB(o.gp().update({name:p.name,length:c}),t.X),$async$cb)
case 7:return A.f(null,r)}})
return A.h($async$cb,r)},
e9(a){return this.mR(a)},
mR(a){var s=0,r=A.i(t.H),q=this,p
var $async$e9=A.d(function(b,c){if(b===1)return A.e(c,r)
for(;;)switch(s){case 0:if((q.b.a.a&30)!==0)A.r(A.C("IDB transaction already completed"))
p=t.X
s=2
return A.a(A.mO(A.u([A.bB(q.e.delete(q.fj(a,9007199254740992,0)),p),A.bB(q.d.delete(a),p)],t.M),t.H),$async$e9)
case 2:return A.f(null,r)}})
return A.h($async$e9,r)}}
A.rB.prototype={
$0(){this.a.b.L()},
$S:1}
A.rC.prototype={
$0(){var s=this.a,r=s.a.error
if(r==null)r=new v.G.DOMException("IDB transaction error")
s.b.ac(r)},
$S:1}
A.rA.prototype={
$1(a){if(a==null)throw A.b(A.aW(this.a,"fileId","File not found in database"))
else return a},
$S:124}
A.rD.prototype={
$1(a){var s=this.a
s.cg(s,this.b,J.cL(a,0,this.c))},
$S:125}
A.rF.prototype={
jV(a,b){var s=0,r=A.i(t.H),q=this,p,o,n,m,l,k
var $async$$2=A.d(function(c,d){if(c===1)return A.e(d,r)
for(;;)switch(s){case 0:p=q.a.e
o=q.b
n=t.gk
s=2
return A.a(A.bB(p.openCursor(v.G.IDBKeyRange.only(A.u([o,a],n))),t.mU),$async$$2)
case 2:m=d
l=t.a.a(B.e.gau(b))
k=t.X
s=m==null?3:5
break
case 3:s=6
return A.a(A.bB(p.put(l,A.u([o,a],n)),k),$async$$2)
case 6:s=4
break
case 5:s=7
return A.a(A.bB(m.update(l),k),$async$$2)
case 7:case 4:return A.f(null,r)}})
return A.h($async$$2,r)},
$2(a,b){return this.jV(a,b)},
$S:126}
A.rE.prototype={
$1(a){var s=this.b.b.i(0,a)
s.toString
return this.a.$2(a,s)},
$S:127}
A.rd.prototype={
ml(a,b,c){B.e.cg(this.b.cC(a,new A.re(this,a)),b,c)},
mD(a,b){var s,r,q,p,o,n,m,l
for(s=b.length,r=0;r<s;r=l){q=a+r
p=B.b.U(q,4096)
o=B.b.aS(q,4096)
n=s-r
if(o!==0)m=Math.min(4096-o,n)
else{m=Math.min(4096,n)
o=0}l=r+m
this.ml(p*4096,o,J.cL(B.e.gau(b),b.byteOffset+r,m))}this.c=Math.max(this.c,a+s)}}
A.re.prototype={
$0(){var s=new Uint8Array(4096),r=this.a.a,q=r.length,p=this.b
if(q>p)B.e.cg(s,0,J.cL(B.e.gau(r),r.byteOffset+p,Math.min(4096,q-p)))
return s},
$S:128}
A.k2.prototype={}
A.cl.prototype={
d0(a){var s=this
if(s.e||s.d.a==null)A.r(A.ec(10))
if(a.fP(s.x)){s.bF(!0)
return a.d.a}else return A.mM(null,t.H)},
bF(a){return this.me(a)},
me(a){var s=0,r=A.i(t.H),q,p=this,o,n
var $async$bF=A.d(function(b,c){if(b===1)return A.e(c,r)
for(;;)switch(s){case 0:if(a&&!p.r){s=1
break}s=!p.f&&!p.x.gE(0)?3:4
break
case 3:p.f=!0
o=p.x
n=A.an(o,o.$ti.h("m.E"))
o.aF(0)
s=5
return A.a(p.d.lN(n).J(new A.ne(p,n,a)),$async$bF)
case 5:case 4:case 1:return A.f(q,r)}})
return A.h($async$bF,r)},
n(){var s=0,r=A.i(t.H),q,p=this,o,n
var $async$n=A.d(function(a,b){if(a===1)return A.e(b,r)
for(;;)switch(s){case 0:if(!p.e){o=p.d0(new A.h7(new A.nf(),new A.L(new A.l($.o,t.D),t.F)))
p.e=!0
p.bF(!1)
q=o
s=1
break}else{n=p.x
if(!n.gE(0)){q=n.gaP(0).d.a
s=1
break}}case 1:return A.f(q,r)}})
return A.h($async$n,r)},
cm(a,b){return this.lf(a,b)},
lf(a,b){var s=0,r=A.i(t.S),q,p=this,o,n
var $async$cm=A.d(function(c,d){if(c===1)return A.e(d,r)
for(;;)switch(s){case 0:n=p.z
s=n.F(b)?3:5
break
case 3:n=n.i(0,b)
n.toString
q=n
s=1
break
s=4
break
case 5:s=6
return A.a(a.eb(b),$async$cm)
case 6:o=d
o.toString
n.m(0,b,o)
q=o
s=1
break
case 4:case 1:return A.f(q,r)}})
return A.h($async$cm,r)},
cU(){var s=0,r=A.i(t.H),q=this,p
var $async$cU=A.d(function(a,b){if(a===1)return A.e(b,r)
for(;;)switch(s){case 0:p=A.u([],t.M)
s=2
return A.a(q.d.cp(new A.nd(q,p),"readonly"),$async$cU)
case 2:s=3
return A.a(A.uT(p,t.H),$async$cU)
case 3:return A.f(null,r)}})
return A.h($async$cU,r)},
nv(){return this.bF(!1)},
eA(a,b){return this.w.d.F(a)?1:0},
h9(a,b){var s=this
s.w.d.H(0,a)
if(!s.y.H(0,a))s.d0(new A.h2(s,a,new A.L(new A.l($.o,t.D),t.F)))},
ha(a){return new v.G.URL(a,"file:///").pathname},
cd(a,b){var s,r,q,p=this,o=a.a
if(o==null)o=A.wn(p.b,"/")
s=p.w
r=s.d.F(o)?1:0
q=s.cd(new A.fE(o),b)
if(r===0)if((b&8)!==0)p.y.q(0,o)
else p.d0(new A.en(p,o,new A.L(new A.l($.o,t.D),t.F)))
return new A.eA(new A.jW(p,q.a,o),0)},
hc(a){}}
A.ne.prototype={
$0(){var s,r,q,p,o=this.a
o.f=!1
for(s=this.b,r=s.length,q=0;q<s.length;s.length===r||(0,A.a6)(s),++q){p=s[q].d.a
if((p.a&30)!==0)A.r(A.C("Future already completed"))
p.be(null)}o.bF(this.c)},
$S:1}
A.nf.prototype={
$1(a){return this.jF(a)},
jF(a){var s=0,r=A.i(t.H)
var $async$$1=A.d(function(b,c){if(b===1)return A.e(c,r)
for(;;)switch(s){case 0:a.c=!0
return A.f(null,r)}})
return A.h($async$$1,r)},
$S:16}
A.nd.prototype={
$1(a){return this.jE(a)},
jE(a){var s=0,r=A.i(t.H),q=this,p,o,n,m,l,k,j
var $async$$1=A.d(function(b,c){if(b===1)return A.e(c,r)
for(;;)switch(s){case 0:s=2
return A.a(a.eh(),$async$$1)
case 2:m=c
l=q.a
l.z.a7(0,m)
p=m.gbm(),p=p.gA(p),o=q.b,l=l.w.d
case 3:if(!p.l()){s=4
break}n=p.gp()
k=l
j=n.a
s=5
return A.a(a.cM(n.b,o),$async$$1)
case 5:k.m(0,j,c)
s=3
break
case 4:return A.f(null,r)}})
return A.h($async$$1,r)},
$S:16}
A.jW.prototype={
eD(a,b){this.b.eD(a,b)},
geC(){return 0},
geE(){return 4096},
h8(){return this.b.d>=2?1:0},
eB(){},
du(){return this.b.du()},
hb(a){this.b.d=a
return null},
hd(a){},
jy(a,b){return 12},
dv(a){var s=this,r=s.a
if(r.e||r.d.a==null)A.r(A.ec(10))
s.b.dv(a)
if(!r.y.W(0,s.c))r.d0(new A.h7(new A.rz(s,a),new A.L(new A.l($.o,t.D),t.F)))},
he(a){this.b.d=a
return null},
cG(a,b){var s,r,q,p,o,n,m=this,l=m.a
if(l.e||l.d.a==null)A.r(A.ec(10))
s=m.c
if(l.y.W(0,s)){m.b.cG(a,b)
return}r=l.w.d.i(0,s)
if(r==null)r=new A.bd(new Uint8Array(0),0)
q=J.cL(B.e.gau(r.a),0,r.b)
m.b.cG(a,b)
p=new Uint8Array(a.length)
B.e.cg(p,0,a)
o=A.u([],t.o6)
n=$.o
o.push(new A.k2(b,p))
l.d0(new A.eH(l,s,q,o,new A.L(new A.l(n,t.D),t.F)))},
$iaO:1,
$ifT:1}
A.rz.prototype={
$1(a){return this.jU(a)},
jU(a){var s=0,r=A.i(t.H),q,p=this,o,n
var $async$$1=A.d(function(b,c){if(b===1)return A.e(c,r)
for(;;)switch(s){case 0:o=p.a
n=a
s=3
return A.a(o.a.cm(a,o.c),$async$$1)
case 3:q=n.cb(0,c,p.b)
s=1
break
case 1:return A.f(q,r)}})
return A.h($async$$1,r)},
$S:16}
A.aD.prototype={
fP(a){a.dL(a.c,this,!1)
return!0}}
A.h7.prototype={
an(a){return this.w.$1(a)}}
A.h2.prototype={
fP(a){var s,r,q,p
if(!a.gE(0)){s=a.gaP(0)
for(r=this.x;s!=null;)if(s instanceof A.h2)if(s.x===r)return!1
else s=s.gdl()
else if(s instanceof A.eH){q=s.gdl()
if(s.x===r){p=s.a
p.toString
p.fp(A.p(s).h("aG.E").a(s))}s=q}else if(s instanceof A.en){if(s.x===r){r=s.a
r.toString
r.fp(A.p(s).h("aG.E").a(s))
return!1}s=s.gdl()}else break}a.dL(a.c,this,!1)
return!0},
an(a){return this.ox(a)},
ox(a){var s=0,r=A.i(t.H),q=this,p,o,n
var $async$an=A.d(function(b,c){if(b===1)return A.e(c,r)
for(;;)switch(s){case 0:p=q.w
o=q.x
s=2
return A.a(p.cm(a,o),$async$an)
case 2:n=c
p.z.H(0,o)
s=3
return A.a(a.e9(n),$async$an)
case 3:return A.f(null,r)}})
return A.h($async$an,r)}}
A.en.prototype={
an(a){return this.ow(a)},
ow(a){var s=0,r=A.i(t.H),q=this,p,o,n
var $async$an=A.d(function(b,c){if(b===1)return A.e(c,r)
for(;;)switch(s){case 0:p=q.x
o=q.w.z
n=p
s=2
return A.a(a.e7(p),$async$an)
case 2:o.m(0,n,c)
return A.f(null,r)}})
return A.h($async$an,r)}}
A.eH.prototype={
fP(a){var s,r=a.b===0?null:a.gaP(0)
for(s=this.x;r!=null;)if(r instanceof A.eH)if(r.x===s){B.c.a7(r.z,this.z)
return!1}else r=r.gdl()
else if(r instanceof A.en){if(r.x===s)break
r=r.gdl()}else break
a.dL(a.c,this,!1)
return!0},
an(a){return this.oy(a)},
oy(a){var s=0,r=A.i(t.H),q=this,p,o,n,m,l,k
var $async$an=A.d(function(b,c){if(b===1)return A.e(c,r)
for(;;)switch(s){case 0:m=q.y
l=new A.rd(m,A.S(t.S,t.p),m.length)
for(m=q.z,p=m.length,o=0;o<m.length;m.length===p||(0,A.a6)(m),++o){n=m[o]
l.mD(n.a,n.b)}k=a
s=3
return A.a(q.w.cm(a,q.x),$async$an)
case 3:s=2
return A.a(k.cc(c,l),$async$an)
case 2:return A.f(null,r)}})
return A.h($async$an,r)}}
A.dO.prototype={
aE(){return"FileType."+this.b}}
A.e3.prototype={
b5(){var s=this.d
if(s!=null)return s
throw A.b(A.C("VFS closed"))},
eA(a,b){var s=$.uK().i(0,a)
if(s==null)return this.e.d.F(a)?1:0
else return this.b5().iV(s)?1:0},
h9(a,b){var s=$.uK().i(0,a)
if(s==null){this.e.d.H(0,a)
return null}else this.b5().dh(s,!1)},
ha(a){return new v.G.URL(a,"file:///").pathname},
cd(a,b){var s,r,q=this,p=a.a
if(p==null)return q.e.cd(a,b)
s=$.uK().i(0,p)
if(s==null)return q.e.cd(a,b)
r=q.b5()
if(!r.iV(s))if((b&4)!==0){r.c6(s).truncate(0)
r.dh(s,!0)}else throw A.b(B.bV)
return new A.eA(new A.kk(q,s,(b&8)!==0),0)},
hc(a){},
n(){var s=this.d
if(s!=null){s.b.close()
s.c.close()
s.d.close()}this.d=null},
bM(a,b){return this.og(a,b)},
oe(a){return this.bM(a,!1)},
og(a,b){var s=0,r=A.i(t.H),q=this,p,o,n,m,l,k
var $async$bM=A.d(function(c,d){if(c===1)return A.e(d,r)
for(;;)switch(s){case 0:m=new A.og(a,b)
s=2
return A.a(m.$1("meta"),$async$bM)
case 2:l=d
k=J.z(l.getSize(),0)
l.truncate(2)
s=3
return A.a(m.$1("database"),$async$bM)
case 3:p=d
s=4
return A.a(m.$1("journal"),$async$bM)
case 4:o=d
n=q.d=new A.rT(new Uint8Array(2),l,p,o)
if(k){n.dh(B.a8,p.getSize()>0)
n.dh(B.a9,o.getSize()>0)}return A.f(null,r)}})
return A.h($async$bM,r)}}
A.og.prototype={
jH(a){var s=0,r=A.i(t.m),q,p=this,o,n
var $async$$1=A.d(function(b,c){if(b===1)return A.e(c,r)
for(;;)switch(s){case 0:o=t.m
s=3
return A.a(A.aq(p.a.getFileHandle(a,{create:!0}),o),$async$$1)
case 3:n=c
s=4
return A.a(A.aq(p.b?n.createSyncAccessHandle({mode:"readwrite-unsafe"}):n.createSyncAccessHandle(),o),$async$$1)
case 4:q=c
s=1
break
case 1:return A.f(q,r)}})
return A.h($async$$1,r)},
$1(a){return this.jH(a)},
$S:129}
A.kk.prototype={
jj(a,b){return A.wk(this.a.b5().c6(this.b),a,{at:b})},
h8(){return this.d>=2?1:0},
eB(){var s=this.a,r=this.b
s.b5().c6(r).flush()
if(this.c)s.b5().dh(r,!1)},
du(){return this.a.b5().c6(this.b).getSize()},
hb(a){this.d=a},
hd(a){this.a.b5().c6(this.b).flush()},
dv(a){this.a.b5().c6(this.b).truncate(a)},
he(a){this.d=a},
cG(a,b){if(A.wl(this.a.b5().c6(this.b),a,{at:b})<a.length)throw A.b(B.bX)}}
A.rT.prototype={
iV(a){var s=this.a
A.wk(this.b,s,{at:0})
return s[a.a]!==0},
dh(a,b){var s=this.a,r=b?1:0
s.$flags&2&&A.A(s)
s[a.a]=r
A.wl(this.b,s,{at:0})},
c6(a){var s
switch(a.a){case 0:s=this.c
break
case 1:s=this.d
break
default:s=null}return s}}
A.px.prototype={
kF(a,b){var s=this,r=s.c
r.a!==$&&A.yz()
r.a=s
r=t.S
A.jS(new A.py(s),r)
A.jS(new A.pz(s),r)
s.r=A.jS(new A.pA(s),r)
s.w=A.jS(new A.pB(s),r)},
d2(a,b){var s=a.length,r=this.d.dart_sqlite3_malloc(s+b),q=A.b3(this.b.buffer,0,null)
s=r+s
B.e.aj(q,r,s,a)
B.e.fG(q,s,s+b,0)
return r},
fw(a){return this.d2(a,0)},
iR(a,b){var s=b==null?null:b
return this.d.dart_sqlite3_updates(a,s)},
iP(a,b){var s=b==null?null:b
return this.d.dart_sqlite3_commits(a,s)},
iQ(a,b){var s=b==null?null:b
return this.d.dart_sqlite3_rollbacks(a,s)}}
A.py.prototype={
$1(a){return this.a.d.sqlite3changeset_finalize(a)},
$S:6}
A.pz.prototype={
$1(a){return this.a.d.sqlite3session_delete(a)},
$S:6}
A.pA.prototype={
$1(a){return this.a.d.sqlite3_close_v2(a)},
$S:6}
A.pB.prototype={
$1(a){return this.a.d.sqlite3_finalize(a)},
$S:6}
A.dJ.prototype={}
A.nP.prototype={
hm(a){var s,r=this,q=r.a
q.start()
r.c=A.aC(q,"message",new A.nT(r),!1,t.m)
s=a.b
if(a.c==null&&s!=null){q=$.hJ()
q.toString
A.ef(q,s,null,null,!1).aK(new A.nU(r),t.P)}},
fd(a){return this.lj(a)},
lj(a){var s=0,r=A.i(t.H),q=this
var $async$fd=A.d(function(b,c){if(b===1)return A.e(c,r)
for(;;)switch(s){case 0:A.Dy(a,new A.nQ(q),q.gj2(),new A.nR(q),new A.nS(q))
return A.f(null,r)}})
return A.h($async$fd,r)},
bQ(a,b,c,d){return this.kf(a,b,c,d,d)},
ce(a,b,c){return this.bQ(a,b,null,c)},
kf(a,b,c,d,e){var s=0,r=A.i(e),q,p=this,o,n,m,l
var $async$bQ=A.d(function(f,g){if(f===1)return A.e(g,r)
for(;;)switch(s){case 0:l={}
if((p.b.a.a&30)!==0)throw A.b(A.zw(null))
o=p.e++
n=new A.l($.o,t.a7)
p.f.m(0,o,new A.L(n,t.h1))
a.i=o
p.a.postMessage(a,A.dA(a))
l.a=!1
if(c!=null)c.J(new A.nV(l,p,o))
s=3
return A.a(n,$async$bQ)
case 3:m=g
l.a=!0
if(J.z(m.t,b.b)){q=d.a(m)
s=1
break}else throw A.b(A.AC(m))
case 1:return A.f(q,r)}})
return A.h($async$bQ,r)},
ly(a){var s,r,q=this,p=q.b
if((p.a.a&30)!==0)return
q.a.postMessage("_disconnect")
s=q.c
if(s!=null)s.u()
s=q.d
if(s!=null)s.u()
for(s=q.f,r=new A.b0(s,s.r,s.e);r.l();)r.d.ac(new A.eZ(a))
s.aF(0)
p.L()},
hZ(){return this.ly(null)}}
A.nT.prototype={
$1(a){if(a.data=="_disconnect"){this.a.hZ()
return}this.a.fd(A.P(a.data))},
$S:2}
A.nU.prototype={
$1(a){this.a.hZ()
a.a.L()},
$S:130}
A.nS.prototype={
$1(a){var s=this.a.f.H(0,a.i)
if(s!=null)s.V(a)},
$S:11}
A.nR.prototype={
$1(a){return this.jG(a)},
jG(a1){var s=0,r=A.i(t.P),q=1,p=[],o=[],n=this,m,l,k,j,i,h,g,f,e,d,c,b,a,a0
var $async$$1=A.d(function(a2,a3){if(a2===1){p.push(a3)
s=q}for(;;)switch(s){case 0:f=null
e=a1.i
d=n.a
c=d.r
b=v.G
a=new b.AbortController()
c.m(0,e,a)
m=a
q=3
j=d.n_(a1,m.signal)
s=6
return A.a(t.nW.b(j)?j:A.bK(j,t.m),$async$$1)
case 6:f=a3
o.push(5)
s=4
break
case 3:q=2
a0=p.pop()
l=A.E(a0)
k=A.M(a0)
if(!(l instanceof A.bm)){b.console.error("Error in worker: "+J.bb(l))
b.console.error("Original trace: "+A.q(k))}b=l
if(b instanceof A.d9){h=A.zQ(b)
g=0}else{g=b instanceof A.bm?1:null
h=null}f={e:J.bb(b),s:g,r:h,i:e,t:"errorResponse"}
o.push(5)
s=4
break
case 2:o=[1]
case 4:q=1
c.H(0,e)
s=o.pop()
break
case 5:c=f
d.a.postMessage(c,A.dA(c))
return A.f(null,r)
case 1:return A.e(p.at(-1),r)}})
return A.h($async$$1,r)},
$S:131}
A.nQ.prototype={
$1(a){var s=this.a.r.H(0,a.i)
if(s!=null)s.abort()},
$S:11}
A.nV.prototype={
$0(){if(!this.a.a){var s={i:this.c,t:"abort"}
this.b.a.postMessage(s,A.dA(s))}},
$S:1}
A.eZ.prototype={
j(a){return"Channel to database worker is closed: "+A.q(this.a)},
$iJ:1}
A.jM.prototype={}
A.iY.prototype={
kA(a,b){var s,r=this
r.a.b.a.aK(new A.o2(r),t.P)
s=r.e
s.a=new A.o3(r)
s.b=new A.o4(r)
r.ii(r.f,new A.o5(r),"notifyCommit")
r.ii(r.r,new A.o6(r),"notifyRollback")},
ii(a,b,c){var s=a.b
s.a=new A.o0(this,a,c,b)
s.b=new A.o1(this,a,b)},
aX(a){var s=0,r=A.i(t.X),q,p=this
var $async$aX=A.d(function(b,c){if(b===1)return A.e(c,r)
for(;;)switch(s){case 0:s=3
return A.a(p.a.bQ({r:a,z:null,i:0,d:p.b,t:"custom"},B.q,null,t.m),$async$aX)
case 3:q=c.r
s=1
break
case 1:return A.f(q,r)}})
return A.h($async$aX,r)},
cD(a,b,c){return this.ou(a,b,c,c)},
ou(a,b,c,d){var s=0,r=A.i(d),q,p=2,o=[],n=[],m=this,l,k,j,i,h,g,f
var $async$cD=A.d(function(e,a0){if(e===1){o.push(a0)
s=p}for(;;)switch(s){case 0:k=m.a
j=m.b
i=t.m
g=A
f=A
s=3
return A.a(k.bQ({i:0,d:j,t:"exclusiveLock"},B.q,b,i),$async$cD)
case 3:h=g.O(f.bx(a0.r))
p=4
s=7
return A.a(a.$1(h),$async$cD)
case 7:l=a0
q=l
n=[1]
s=5
break
n.push(6)
s=5
break
case 4:n=[2]
case 5:p=2
s=8
return A.a(k.ce({z:h,i:0,d:j,t:"releaseLock"},B.q,i),$async$cD)
case 8:s=n.pop()
break
case 6:case 1:return A.f(q,r)
case 2:return A.e(o.at(-1),r)}})
return A.h($async$cD,r)},
cI(a,b,c,d){return this.ka(a,b,c,d)},
ka(a,b,c,d){var s=0,r=A.i(t.ii),q,p=this,o,n,m,l,k
var $async$cI=A.d(function(e,f){if(e===1)return A.e(f,r)
for(;;)switch(s){case 0:m=A.va(c)
l=d==null?null:d
s=3
return A.a(p.a.bQ({s:a,p:m.a,v:m.b,z:l,r:!0,c:b,i:0,d:p.b,t:"runQuery"},B.bz,null,t.m),$async$cI)
case 3:k=f
l=k.x
o=k.y
n=A.AE(k)
n.toString
q=new A.ka(l,o,n)
s=1
break
case 1:return A.f(q,r)}})
return A.h($async$cI,r)},
$iwf:1}
A.o2.prototype={
$1(a){var s=this.a,r=s.c
if((r.a.a&30)===0){s=A.u([s.e.n(),s.r.b.n(),s.f.b.n()],t.en)
r.V(A.uT(s,t.z))}},
$S:8}
A.o3.prototype={
$0(){var s,r=this.a
if(r.d==null){s=r.a.w
r.d=new A.ao(s,A.p(s).h("ao<1>")).O(new A.nZ(r))}if((r.c.a.a&30)===0)r.a.ce({a:!0,i:0,d:r.b,t:"updateRequest"},B.q,t.m)},
$S:0}
A.nZ.prototype={
$1(a){var s
if(J.z(a.t,"notifyUpdate")){s=this.a
if(J.z(a.d,s.b))s.e.q(0,new A.b5(B.bs[a.k],a.u,a.r))}},
$S:2}
A.o4.prototype={
$0(){var s=this.a,r=s.d
if(r!=null)r.u()
s.d=null
if((s.c.a.a&30)===0)s.a.ce({a:!1,i:0,d:s.b,t:"updateRequest"},B.q,t.m)},
$S:1}
A.o5.prototype={
$1(a){return{a:a,i:0,d:this.a.b,t:"commitRequest"}},
$S:46}
A.o6.prototype={
$1(a){return{a:a,i:0,d:this.a.b,t:"rollbackRequest"}},
$S:46}
A.o0.prototype={
$0(){var s,r,q=this,p=q.b
if(p.a==null){s=q.a
r=s.a.w
p.a=new A.ao(r,A.p(r).h("ao<1>")).O(new A.o_(s,q.c,p))}p=q.a
if((p.c.a.a&30)===0)p.a.ce(q.d.$1(!0),B.q,t.m)},
$S:0}
A.o_.prototype={
$1(a){if(J.z(a.t,this.b)&&J.z(a.d,this.a.b))this.c.b.q(0,null)},
$S:2}
A.o1.prototype={
$0(){var s=this.b,r=s.a
if(r!=null)r.u()
s.a=null
s=this.a
if((s.c.a.a&30)===0)s.a.ce(this.c.$1(!1),B.q,t.m)},
$S:1}
A.jz.prototype={
aZ(a,b){return this.nB(a,b)},
nB(a,b){var s=0,r=A.i(t.m),q,p=this
var $async$aZ=A.d(function(c,d){if(c===1)return A.e(d,r)
for(;;)switch(s){case 0:s=3
return A.a(p.x.$1(a.r),$async$aZ)
case 3:q={r:d,i:a.i,t:"simpleSuccessResponse"}
s=1
break
case 1:return A.f(q,r)}})
return A.h($async$aZ,r)},
fH(a){this.w.q(0,a)}}
A.mc.prototype={
fz(a){var s=0,r=A.i(t.kS),q,p=this,o
var $async$fz=A.d(function(b,c){if(b===1)return A.e(c,r)
for(;;)switch(s){case 0:o={port:a.a,lockName:a.b}
q=A.Az(A.B5(new A.dJ(o.port,o.lockName,null),p.d),0)
s=1
break
case 1:return A.f(q,r)}})
return A.h($async$fz,r)}}
A.md.prototype={
br(a){return this.o1(a)},
o1(a){var s=0,r=A.i(t.w),q
var $async$br=A.d(function(b,c){if(b===1)return A.e(c,r)
for(;;)switch(s){case 0:q=A.pG(a,null)
s=1
break
case 1:return A.f(q,r)}})
return A.h($async$br,r)}}
A.i7.prototype={}
A.lY.prototype={}
A.cy.prototype={
n(){this.gd3().n()}}
A.r5.prototype={}
A.ij.prototype={
ej(){var s=0,r=A.i(t.H),q=this
var $async$ej=A.d(function(a,b){if(a===1)return A.e(b,r)
for(;;)switch(s){case 0:s=!q.c?2:3
break
case 2:s=4
return A.a(q.a.oe(q.b),$async$ej)
case 4:case 3:return A.f(null,r)}})
return A.h($async$ej,r)},
h0(){var s=0,r=A.i(t.H),q=this
var $async$h0=A.d(function(a,b){if(a===1)return A.e(b,r)
for(;;)switch(s){case 0:if(!q.c)q.a.n()
return A.f(null,r)}})
return A.h($async$h0,r)}}
A.mR.prototype={
oz(a){var s=this.a,r=this.d
if(this.c)return s.transfer(r)
else return s.slice(0,r)},
lv(a){var s,r,q,p=this,o=p.b
for(s=o;s<a;){s*=2
p.b=s}if(p.c)p.a=p.a.transfer(s)
else{r=v.G
q=new r.ArrayBuffer(s)
new r.Uint8Array(q,0,p.b).set(new r.Uint8Array(p.a,0,o))
p.a=q}}}
A.pQ.prototype={
$1(a){var s=new A.l($.o,t.D),r=new A.bU(new A.L(s,t.F))
this.a.a=r
this.b.V(r)
return A.wm(s)},
$S:47}
A.pR.prototype={
$2(a,b){var s,r,q
A.P(a)
s=J.z(a.name,"AbortError")
r=this.a.a
if(r!=null){if((r.a.a.a&30)===0){q=this.b
if(q!=null)q.$0()}}else{q=this.c
if(s)q.b7(new A.bm("Operation was cancelled",null),b)
else q.b7(a,b)}return null},
$S:134}
A.bU.prototype={}
A.i9.prototype={
gmF(){if(this.d.a)return!1
return!this.e||this.r!=null},
bT(a){return this.kP(a)},
kP(a){var s=0,r=A.i(t.H),q=1,p=[],o=[],n=this,m,l,k,j,i,h,g
var $async$bT=A.d(function(b,c){if(b===1){p.push(c)
s=q}for(;;)switch(s){case 0:h=$.hJ()
h.toString
m=h
l=null
k=null
j=null
q=3
s=6
return A.a(A.ef(m,n.c,a,null,!1),$async$bT)
case 6:l=c
s=7
return A.a(A.ef(m,n.a,null,n.glm(),!0),$async$bT)
case 7:k=c
s=8
return A.a(A.ef(m,n.b,a,null,!1),$async$bT)
case 8:j=c
h=n.f
h=h==null?null:h.ej()
s=9
return A.a(h instanceof A.l?h:A.bK(h,t.H),$async$bT)
case 9:n.r=new A.N(k,j)
o.push(5)
s=4
break
case 3:q=2
g=p.pop()
h=k
if(h!=null)h.a.L()
h=j
if(h!=null)h.a.L()
throw g
o.push(5)
s=4
break
case 2:o=[1]
case 4:q=1
h=l
if(h!=null)h.a.L()
s=o.pop()
break
case 5:return A.f(null,r)
case 1:return A.e(p.at(-1),r)}})
return A.h($async$bT,r)},
ln(){this.jn()},
fT(a,b,c){return this.d.ew(new A.mq(this,a,b,c),b,c)},
jn(){return this.d.h7(new A.mr(this),t.H)}}
A.mq.prototype={
$0(){var s,r=this,q=r.a
if(!q.e||q.r!=null)return r.b.$0()
s=r.d
return q.bT(r.c).aK(new A.mp(r.b,s),s)},
$S(){return this.d.h("0/()")}}
A.mp.prototype={
$1(a){return this.a.$0()},
$S(){return this.b.h("0/(~)")}}
A.mr.prototype={
$0(){var s,r,q,p=this.a,o=p.r
if(o!=null){s=o.a
r=o.b
q=p.f
if(q!=null)q.h0()
s.a.L()
r.a.L()
p.r=null}},
$S:1}
A.dV.prototype={
ew(a,b,c){return this.oK(a,b,c,c)},
h7(a,b){return this.ew(a,null,b)},
oK(a,b,c,d){var s=0,r=A.i(d),q,p=this,o,n,m,l,k,j,i,h,g
var $async$ew=A.d(function(e,f){if(e===1)return A.e(f,r)
for(;;)switch(s){case 0:h={}
g=b==null
if(J.z(g?null:b.aborted,!0))throw A.b(B.B)
h.a=!1
o=new A.nH(h,p)
if(!p.a){h.a=p.a=!0
q=A.dP(a,c).J(o)
s=1
break}else{n={}
m=new A.l($.o,c.h("l<0>"))
l=new A.L(m,c.h("L<0>"))
n.a=null
h=new A.nG(h,n,l,a,c)
if(!g)n.a=A.aC(b,"abort",new A.nF(n,p,l,h),!1,t.m)
g=p.b
n=g.a
k=g.c
n[k]=h
n=n.length
k=(k+1&n-1)>>>0
g.c=k
if(g.b===k){j=A.b1(n*2,null,!1,g.$ti.h("1?"))
h=g.a
n=g.b
i=h.length-n
B.c.R(j,0,i,h,n)
B.c.R(j,i,i+g.b,g.a,0)
g.b=0
g.c=g.a.length
g.a=j}++g.d
q=m.J(o)
s=1
break}case 1:return A.f(q,r)}})
return A.h($async$ew,r)}}
A.nH.prototype={
$0(){var s,r,q,p
if(!this.a.a)return
s=this.b
r=s.b
if(!r.gE(0)){s=r.b
if(s===r.c)A.r(A.bV());++r.d
q=r.a
p=q[s]
if(p==null)p=r.$ti.c.a(p)
q[s]=null
r.b=(s+1&q.length-1)>>>0
p.$0()}else s.a=!1},
$S:0}
A.nG.prototype={
$0(){var s,r=this
r.a.a=!0
s=r.b.a
if(s!=null)s.u()
r.c.V(A.dP(r.d,r.e))},
$S:0}
A.nF.prototype={
$1(a){var s,r=this
r.a.a.u()
s=r.c
if((s.a.a&30)===0){r.b.b.H(0,r.d)
s.ac(B.B)}},
$S:2}
A.cT.prototype={
gjs(){var s,r,q,p,o,n=this,m=t.s,l=A.u([],m)
for(s=n.a,r=s.length,q=0;q<s.length;s.length===r||(0,A.a6)(s),++q){p=s[q]
B.c.a7(l,A.u([p.a.b,p.b],m))}o={}
o.a=l
o.b=n.b
o.c=n.c
o.d=n.e
o.e=!1
o.f=!1
o.g=n.d
return o}}
A.mC.prototype={
$1(a){if(a!=null)return A.ak(a)
return null},
$S:135}
A.oa.prototype={
$1(a){return a},
$S:14}
A.ob.prototype={
$1(a){return a==null?null:a},
$S:137}
A.ft.prototype={
aE(){return"MessageType."+this.b}}
A.o9.prototype={
da(a,b){var s=A.aw(new A.a1(!1,null,null,"Unsupported request "+A.q(a.t)),null),r=new A.l($.o,t.e)
r.T(s)
return r},
ed(a,b){var s=A.aw(new A.a1(!1,null,null,"Unsupported request "+A.q(a.t)),null),r=new A.l($.o,t.e)
r.T(s)
return r},
aZ(a,b){var s=A.aw(new A.a1(!1,null,null,"Unsupported request "+A.q(a.t)),null),r=new A.l($.o,t.e)
r.T(s)
return r},
ct(a,b){var s=A.aw(new A.a1(!1,null,null,"Unsupported request "+A.q(a.t)),null),r=new A.l($.o,t.e)
r.T(s)
return r},
cu(a,b){var s=A.aw(new A.a1(!1,null,null,"Unsupported request "+A.q(a.t)),null),r=new A.l($.o,t.e)
r.T(s)
return r},
cs(a,b){var s=A.aw(new A.a1(!1,null,null,"Unsupported request "+A.q(a.t)),null),r=new A.l($.o,t.e)
r.T(s)
return r},
de(a,b){var s=A.aw(new A.a1(!1,null,null,"Unsupported request "+A.q(a.t)),null),r=new A.l($.o,t.e)
r.T(s)
return r},
d9(a,b){var s=A.aw(new A.a1(!1,null,null,"Unsupported request "+A.q(a.t)),null),r=new A.l($.o,t.e)
r.T(s)
return r},
j3(a,b){var s=A.aw(new A.a1(!1,null,null,"Unsupported request "+A.q(a.t)),null),r=new A.l($.o,t.e)
r.T(s)
return r},
d7(a,b){var s=A.aw(new A.a1(!1,null,null,"Unsupported request "+A.q(a.t)),null),r=new A.l($.o,t.e)
r.T(s)
return r},
dc(a,b){var s=A.aw(new A.a1(!1,null,null,"Unsupported request "+A.q(a.t)),null),r=new A.l($.o,t.e)
r.T(s)
return r},
df(a,b){var s=A.aw(new A.a1(!1,null,null,"Unsupported request "+A.q(a.t)),null),r=new A.l($.o,t.e)
r.T(s)
return r},
dd(a,b){var s=A.aw(new A.a1(!1,null,null,"Unsupported request "+A.q(a.t)),null),r=new A.l($.o,t.e)
r.T(s)
return r},
d8(a,b){var s=A.aw(new A.a1(!1,null,null,"Unsupported request "+A.q(a.t)),null),r=new A.l($.o,t.e)
r.T(s)
return r},
j0(a,b){var s=A.aw(new A.a1(!1,null,null,"Unsupported request "+A.q(a.t)),null),r=new A.l($.o,t.e)
r.T(s)
return r},
j4(a,b){var s=A.aw(new A.a1(!1,null,null,"Unsupported request "+A.q(a.t)),null),r=new A.l($.o,t.e)
r.T(s)
return r},
j1(a,b){var s=A.aw(new A.a1(!1,null,null,"Unsupported request "+A.q(a.t)),null),r=new A.l($.o,t.e)
r.T(s)
return r},
n_(a,b){var s,r,q=this
switch(a.t){case"open":return q.da(a,b)
case"connect":return q.ed(a,b)
case"custom":return q.aZ(a,b)
case"fileSystemExists":return q.ct(a,b)
case"fileSystemFlush":return q.cu(a,b)
case"fileSystemAccess":return q.cs(a,b)
case"runQuery":return q.de(a,b)
case"exclusiveLock":return q.d9(a,b)
case"releaseLock":return q.j3(a,b)
case"closeDatabase":return q.d7(a,b)
case"openAdditionalConnection":return q.dc(a,b)
case"updateRequest":return q.df(a,b)
case"rollbackRequest":return q.dd(a,b)
case"commitRequest":return q.d8(a,b)
case"dedicatedCompatibilityCheck":return q.j0(a,b)
case"sharedCompatibilityCheck":return q.j4(a,b)
case"dedicatedInSharedCompatibilityCheck":return q.j1(a,b)
default:s=A.aw(new A.a1(!1,null,null,"Unsupported request "+A.q(a.t)),null)
r=new A.l($.o,t.e)
r.T(s)
return r}}}
A.ck.prototype={
aE(){return"FileSystemImplementation."+this.b}}
A.bt.prototype={
aE(){return"TypeCode."+this.b},
iS(a){var s,r=null,q=r
switch(this.a){case 0:q=A.r(A.H("Unsupported type code",r))
break
case 1:a=A.O(A.bx(a))
q=a
break
case 2:q=t.bJ.a(a).toString()
s=A.Bl(q,r)
if(s==null)A.r(A.ai("Could not parse BigInt",q,r))
q=s
break
case 3:A.bx(a)
q=a
break
case 4:A.ak(a)
q=a
break
case 5:t.Z.a(a)
q=a
break
case 7:A.aV(a)
q=a
break
case 6:break}return q}}
A.cj.prototype={
iF(a){var s,r,q,p,o,n,m,l,k,j,i,h,g,f,e="binding parameter",d=a.a,c=d.c
d=d.b
s=c.d
r=s.sqlite3_bind_parameter_count(d)
q=this.a
p=q.length
if(p!==r)throw A.b(A.H("Expected "+A.q(r)+" parameters, got "+A.q(p),null))
a.e=this
for(r=this.c,o=v.G,n=t.Z,m=t.bJ,l=0;l<p;l=i){k=r[l]
j=k>=8?B.w:B.I[k]
i=l+1
h=q[l]
switch(j.a){case 1:k=s.sqlite3_bind_int64(d,i,o.BigInt(A.O(A.bx(h))))
if(k!==0)a.bv(k,e)
break
case 2:k=s.sqlite3_bind_int64(d,i,m.a(h))
if(k!==0)a.bv(k,e)
break
case 3:k=s.sqlite3_bind_double(d,i,A.bx(h))
if(k!==0)a.bv(k,e)
break
case 4:g=B.o.av(A.ak(h))
k=s.dart_sqlite3_bind_text(d,i,c.fw(g),g.length)
if(k!==0)a.bv(k,e)
break
case 5:n.a(h)
k=s.dart_sqlite3_bind_blob(d,i,c.fw(h),h.length)
if(k!==0)a.bv(k,e)
break
case 6:k=s.sqlite3_bind_null(d,i)
if(k!==0)a.bv(k,e)
break
case 7:f=A.aV(h)?1:0
k=s.sqlite3_bind_int64(d,i,o.BigInt(f))
if(k!==0)a.bv(k,e)
break
case 0:throw A.b(A.Q("Unknown type code"))}}},
gk(a){return this.a.length},
sk(a,b){this.is()},
i(a,b){var s=this.c[b],r=s>=8?B.w:B.I[s]
return r.iS(this.a[b])},
m(a,b,c){this.is()},
is(){throw A.b(A.Q("decodeValues list is unmodifiable"))}}
A.u5.prototype={
$1(a){this.b.transaction.abort()
this.a.a=!1},
$S:11}
A.lD.prototype={
$1(a){this.a.V(this.c.a(this.b.result))},
$S:2}
A.lE.prototype={
$1(a){var s=this.b.error
if(s==null)s=a
this.a.ac(s)},
$S:2}
A.lH.prototype={
$1(a){this.a.V(this.c.a(this.b.result))},
$S:2}
A.lI.prototype={
$1(a){var s=this.b.error
if(s==null)s=a
this.a.ac(s)},
$S:2}
A.lJ.prototype={
$1(a){var s=this.b.error
if(s==null)s=a
this.a.ac(s)},
$S:2}
A.nO.prototype={
ng(){var s,r,q,p
for(s=this.b,r=new A.b0(s,s.r,s.e);r.l();){q=r.d
if(!q.r){q.r=!0
if(!q.f){p=q.a
p.c.d.sqlite3_reset(p.b)
q.f=!0}q=q.a
p=q.c
p.d.sqlite3_finalize(q.b)
p=p.w
if(p!=null){p=p.a
if(p!=null)p.unregister(q.d)}}}s.aF(0)}}
A.fd.prototype={
aE(){return"FileType."+this.b}}
A.cv.prototype={
aE(){return"StorageMode."+this.b}}
A.d5.prototype={
j(a){return"Remote error: "+this.a},
$iJ:1}
A.bm.prototype={}
A.r6.prototype={
eI(){var s=v.G
if(!("Worker" in s))return null
return new A.r4(new s.Worker(this.a,{name:"sqlite3_worker"}))}}
A.ts.prototype={}
A.r4.prototype={}
A.tH.prototype={
$1(a){return A.P(a.data)},
$S:139}
A.hr.prototype={
u(){var s=this.a
if(s!=null)s.u()
this.a=null}}
A.el.prototype={
n(){var s=0,r=A.i(t.H),q=this,p,o,n
var $async$n=A.d(function(a,b){if(a===1)return A.e(b,r)
for(;;)switch(s){case 0:q.c.u()
q.d.u()
q.e.u()
for(p=q.w,o=p.length,n=0;n<p.length;p.length===o||(0,A.a6)(p),++n)p[n].abort()
B.c.aF(p)
p=q.f
if(p!=null)p.b.L()
s=2
return A.a(q.a.d5(),$async$n)
case 2:return A.f(null,r)}})
return A.h($async$n,r)},
ij(a){var s=new v.G.AbortController()
a.onabort=A.tJ(new A.qX(s))
this.w.push(s)
return s},
ev(a,b,c,d){var s,r,q,p=this,o=null
if(a==null){s=p.a.f
if(!s.gmF()){r=p.ij(b)
o=s.fT(c,r.signal,d).J(new A.r0(p,r))}}else{s=p.f
if((s==null?null:s.a)!==a)throw A.b(A.C("Requested operation on inactive lock state."))}if(o==null)o=A.dP(c,d)
q=p.a.z
return q instanceof A.cl?o.J(q.gnu()):o},
od(a){var s=this,r=s.ij(a),q=new A.l($.o,t.hy),p=new A.a9(q,t.ho),o=t.H
A.im(s.a.f.fT(new A.qY(s,p),r.signal,o),new A.qZ(p),o,t.K)
return q.J(new A.r_(s,r))}}
A.qX.prototype={
$0(){return this.a.abort()},
$S:0}
A.r0.prototype={
$0(){B.c.H(this.a.w,this.b)},
$S:1}
A.qY.prototype={
$0(){var s=this.a,r=s.r++,q=new A.l($.o,t.D)
s.f=new A.N(r,new A.a9(q,t.h))
this.b.V(r)
return q},
$S:3}
A.qZ.prototype={
$2(a,b){var s=this.a
if((s.a.a&30)===0)s.b7(a,b)},
$S:7}
A.r_.prototype={
$0(){B.c.H(this.a.w,this.b)},
$S:1}
A.ek.prototype={
kI(a,b,c){this.b.a.J(new A.qL(this))},
cn(a,b){return this.li(a,b)},
li(a,b){var s=0,r=A.i(t.m),q,p=this
var $async$cn=A.d(function(c,d){if(c===1)return A.e(d,r)
for(;;)switch(s){case 0:s=3
return A.a(p.w.iL(a),$async$cn)
case 3:q={r:d.gjs(),i:a.i,t:"simpleSuccessResponse"}
s=1
break
case 1:return A.f(q,r)}})
return A.h($async$cn,r)},
j0(a,b){return this.cn(a,b)},
j1(a,b){return this.cn(a,b)},
j4(a,b){return this.cn(a,b)},
ed(a,b){return this.nA(a,b)},
nA(a,b){var s=0,r=A.i(t.m),q,p=this,o,n
var $async$ed=A.d(function(c,d){if(c===1)return A.e(d,r)
for(;;)switch(s){case 0:n=p.w.ghV()
n.toString
o={r:a.r,i:0,d:null,t:"connect"}
n.a.postMessage(o,A.dA(o))
q={r:null,i:a.i,t:"simpleSuccessResponse"}
s=1
break
case 1:return A.f(q,r)}})
return A.h($async$ed,r)},
aZ(a,b){return this.nC(a,b)},
nC(a,b){var s=0,r=A.i(t.m),q,p=this,o,n,m,l,k
var $async$aZ=A.d(function(c,d){if(c===1)return A.e(d,r)
for(;;)switch(s){case 0:k=a.d
s=k!=null?3:5
break
case 3:o=p.hF(k)
n=a.z
m=a.r
s=7
return A.a(o.a.gbu(),$async$aZ)
case 7:s=6
return A.a(d.cr(p,new A.lY(new A.qO(o,n,b),m)),$async$aZ)
case 6:l=d
s=4
break
case 5:s=8
return A.a(p.w.b.cr(p,new A.i7(a)),$async$aZ)
case 8:l=d
case 4:q={r:l,i:a.i,t:"simpleSuccessResponse"}
s=1
break
case 1:return A.f(q,r)}})
return A.h($async$aZ,r)},
da(a,b){return this.nJ(a,b)},
nJ(a,b){var s=0,r=A.i(t.m),q,p=this
var $async$da=A.d(function(c,d){if(c===1)return A.e(d,r)
for(;;)switch(s){case 0:s=3
return A.a(p.w.y.h7(new A.qR(p,a),t.m),$async$da)
case 3:q=d
s=1
break
case 1:return A.f(q,r)}})
return A.h($async$da,r)},
de(a,b){return this.nN(a,b)},
nN(a,b){var s=0,r=A.i(t.m),q,p=this,o,n,m
var $async$de=A.d(function(c,d){if(c===1)return A.e(d,r)
for(;;)switch(s){case 0:o=p.aW(a)
n=o.a
s=3
return A.a(n.gbu(),$async$de)
case 3:m=d
q=o.ev(a.z,b,new A.qU(m,a,n),t.m)
s=1
break
case 1:return A.f(q,r)}})
return A.h($async$de,r)},
d9(a,b){return this.nF(a,b)},
nF(a,b){var s=0,r=A.i(t.m),q,p=this
var $async$d9=A.d(function(c,d){if(c===1)return A.e(d,r)
for(;;)switch(s){case 0:s=3
return A.a(p.aW(a).od(b),$async$d9)
case 3:q={r:d,i:a.i,t:"simpleSuccessResponse"}
s=1
break
case 1:return A.f(q,r)}})
return A.h($async$d9,r)},
j3(a,b){var s=this.aW(a),r=a.z,q=s.f
if((q==null?null:q.a)!==r)A.r(A.C("Lock to be released is not active."))
q.b.L()
s.f=null
return{r:null,i:a.i,t:"simpleSuccessResponse"}},
d8(a,b){return this.nz(a,b)},
nz(a,b){var s=0,r=A.i(t.m),q,p=this,o,n
var $async$d8=A.d(function(c,d){if(c===1)return A.e(d,r)
for(;;)switch(s){case 0:o=p.aW(a)
n=o.e
s=a.a?3:5
break
case 3:s=6
return A.a(p.ci(n,new A.qN(p,o),a),$async$d8)
case 6:q=d
s=1
break
s=4
break
case 5:n.u()
q={r:null,i:a.i,t:"simpleSuccessResponse"}
s=1
break
case 4:case 1:return A.f(q,r)}})
return A.h($async$d8,r)},
dd(a,b){return this.nM(a,b)},
nM(a,b){var s=0,r=A.i(t.m),q,p=this,o,n
var $async$dd=A.d(function(c,d){if(c===1)return A.e(d,r)
for(;;)switch(s){case 0:o=p.aW(a)
n=o.d
s=a.a?3:5
break
case 3:s=6
return A.a(p.ci(n,new A.qT(p,o),a),$async$dd)
case 6:q=d
s=1
break
s=4
break
case 5:n.u()
q={r:null,i:a.i,t:"simpleSuccessResponse"}
s=1
break
case 4:case 1:return A.f(q,r)}})
return A.h($async$dd,r)},
df(a,b){return this.nO(a,b)},
nO(a,b){var s=0,r=A.i(t.m),q,p=this,o,n
var $async$df=A.d(function(c,d){if(c===1)return A.e(d,r)
for(;;)switch(s){case 0:o=p.aW(a)
n=o.c
s=a.a?3:5
break
case 3:s=6
return A.a(p.ci(n,new A.qW(p,o),a),$async$df)
case 6:q=d
s=1
break
s=4
break
case 5:n.u()
q={r:null,i:a.i,t:"simpleSuccessResponse"}
s=1
break
case 4:case 1:return A.f(q,r)}})
return A.h($async$df,r)},
dc(a,b){return this.nK(a,b)},
nK(a,b){var s=0,r=A.i(t.m),q,p=this,o,n,m
var $async$dc=A.d(function(c,d){if(c===1)return A.e(d,r)
for(;;)switch(s){case 0:m=p.aW(a).a;++m.w
s=3
return A.a(A.u6(),$async$dc)
case 3:o=d
n=o.a
p.w.hn(o.b).x.push(A.xf(m,0))
q={r:n,i:a.i,t:"endpointResponse"}
s=1
break
case 1:return A.f(q,r)}})
return A.h($async$dc,r)},
d7(a,b){return this.ny(a,b)},
ny(a,b){var s=0,r=A.i(t.m),q,p=this,o
var $async$d7=A.d(function(c,d){if(c===1)return A.e(d,r)
for(;;)switch(s){case 0:o=p.aW(a)
B.c.H(p.x,o)
s=3
return A.a(o.n(),$async$d7)
case 3:q={r:null,i:a.i,t:"simpleSuccessResponse"}
s=1
break
case 1:return A.f(q,r)}})
return A.h($async$d7,r)},
cu(a,b){return this.nI(a,b)},
nI(a,b){var s=0,r=A.i(t.m),q,p=this,o
var $async$cu=A.d(function(c,d){if(c===1)return A.e(d,r)
for(;;)switch(s){case 0:s=3
return A.a(p.aW(a).a.gbP(),$async$cu)
case 3:o=d
s=o instanceof A.cl?4:5
break
case 4:s=6
return A.a(o.bF(!1),$async$cu)
case 6:case 5:q={r:null,i:a.i,t:"simpleSuccessResponse"}
s=1
break
case 1:return A.f(q,r)}})
return A.h($async$cu,r)},
cs(a,b){return this.nG(a,b)},
nG(a,b){var s=0,r=A.i(t.m),q,p=this,o,n,m,l,k,j
var $async$cs=A.d(function(c,d){if(c===1)return A.e(d,r)
for(;;)switch(s){case 0:o=p.aW(a)
n=B.ad[a.f]
m=a.b
l=o
k=b
j=A
s=4
return A.a(o.a.gbP(),$async$cs)
case 4:s=3
return A.a(l.ev(null,k,new j.qP(d,n,m,a),t.m),$async$cs)
case 3:q=d
s=1
break
case 1:return A.f(q,r)}})
return A.h($async$cs,r)},
ct(a,b){return this.nH(a,b)},
nH(a,b){var s=0,r=A.i(t.m),q,p=this,o,n,m,l
var $async$ct=A.d(function(c,d){if(c===1)return A.e(d,r)
for(;;)switch(s){case 0:o=p.aW(a)
n=o
m=b
l=A
s=4
return A.a(o.a.gbP(),$async$ct)
case 4:s=3
return A.a(n.ev(null,m,new l.qQ(d,a),t.y),$async$ct)
case 3:q={r:d,i:a.i,t:"simpleSuccessResponse"}
s=1
break
case 1:return A.f(q,r)}})
return A.h($async$ct,r)},
ci(a,b,c){return this.ki(a,b,c)},
ki(a,b,c){var s=0,r=A.i(t.m),q,p
var $async$ci=A.d(function(d,e){if(d===1)return A.e(e,r)
for(;;)switch(s){case 0:s=a.a==null?3:4
break
case 3:p=a
s=5
return A.a(b.$0(),$async$ci)
case 5:p.a=e
case 4:q={r:null,i:c.i,t:"simpleSuccessResponse"}
s=1
break
case 1:return A.f(q,r)}})
return A.h($async$ci,r)},
fH(a){},
aX(a){var s=0,r=A.i(t.X),q,p=this
var $async$aX=A.d(function(b,c){if(b===1)return A.e(c,r)
for(;;)switch(s){case 0:s=3
return A.a(p.ce({r:a,z:null,i:0,d:null,t:"custom"},B.q,t.m),$async$aX)
case 3:q=c.r
s=1
break
case 1:return A.f(q,r)}})
return A.h($async$aX,r)},
hF(a){return B.c.iZ(this.x,new A.qK(a))},
aW(a){var s=a.d
if(s!=null)return this.hF(s)
else throw A.b(A.H("Request requires database id",null))},
$iwc:1}
A.qL.prototype={
$0(){var s=0,r=A.i(t.H),q=this,p,o,n
var $async$$0=A.d(function(a,b){if(a===1)return A.e(b,r)
for(;;)switch(s){case 0:p=q.a.x,o=p.length,n=0
case 2:if(!(n<p.length)){s=4
break}s=5
return A.a(p[n].n(),$async$$0)
case 5:case 3:p.length===o||(0,A.a6)(p),++n
s=2
break
case 4:B.c.aF(p)
return A.f(null,r)}})
return A.h($async$$0,r)},
$S:3}
A.qO.prototype={
$1$1(a,b){return this.a.ev(this.b,this.c,a,b)},
$1(a){return this.$1$1(a,t.z)},
$S:140}
A.qR.prototype={
$0(){var s=0,r=A.i(t.m),q,p=2,o=[],n=this,m,l,k,j,i,h,g
var $async$$0=A.d(function(a,b){if(a===1){o.push(b)
s=p}for(;;)switch(s){case 0:j=n.a
i=j.w
h=n.b
s=3
return A.a(i.br(h.u),$async$$0)
case 3:m=null
l=null
p=5
m=i.nt(h.d,A.zV(h.s),h.c,h.a)
s=8
return A.a(h.o?m.gbP():m.gbu(),$async$$0)
case 8:l=A.xf(m,null)
j.x.push(l)
i={r:m.b,i:h.i,t:"simpleSuccessResponse"}
q=i
s=1
break
p=2
s=7
break
case 5:p=4
g=o.pop()
s=m!=null?9:10
break
case 9:B.c.H(j.x,l)
s=11
return A.a(m.d5(),$async$$0)
case 11:case 10:throw g
s=7
break
case 4:s=2
break
case 7:case 1:return A.f(q,r)
case 2:return A.e(o.at(-1),r)}})
return A.h($async$$0,r)},
$S:141}
A.qU.prototype={
$0(){var s,r,q,p,o,n,m=null,l=this.a.gd3(),k=this.b
if(k.c){s=l.b
s=s.a.d.sqlite3_get_autocommit(s.b)!==0}else s=!1
if(s)throw A.b(A.C("Database is not in a transaction"))
s=k.p
r=k.v
r.toString
q=new A.cj(s,r,A.b3(r,0,m))
s=this.c
r=v.G
p=l.b
o=p.a
p=p.b
if(k.r){n=s.k9(l,k.s,q)
n.i=k.i
k=o.d
n.x=k.sqlite3_get_autocommit(p)!==0
n.y=A.O(r.Number(k.sqlite3_last_insert_rowid(p)))
return n}else{s.nm(l,k.s,q)
s=o.d
return A.yr(s.sqlite3_get_autocommit(p)!==0,m,A.O(r.Number(s.sqlite3_last_insert_rowid(p))),k.i,m,m,m)}},
$S:20}
A.qN.prototype={
$0(){var s=0,r=A.i(t.ey),q,p=this,o
var $async$$0=A.d(function(a,b){if(a===1)return A.e(b,r)
for(;;)switch(s){case 0:o=p.b
s=3
return A.a(o.a.gbu(),$async$$0)
case 3:q=b.gd3().eX().gbA().O(new A.qM(p.a,o))
s=1
break
case 1:return A.f(q,r)}})
return A.h($async$$0,r)},
$S:49}
A.qM.prototype={
$1(a){var s={d:this.b.b,t:"notifyCommit"}
this.a.a.postMessage(s,A.dA(s))},
$S:18}
A.qT.prototype={
$0(){var s=0,r=A.i(t.ey),q,p=this,o
var $async$$0=A.d(function(a,b){if(a===1)return A.e(b,r)
for(;;)switch(s){case 0:o=p.b
s=3
return A.a(o.a.gbu(),$async$$0)
case 3:q=b.gd3().m5().gbA().O(new A.qS(p.a,o))
s=1
break
case 1:return A.f(q,r)}})
return A.h($async$$0,r)},
$S:49}
A.qS.prototype={
$1(a){var s={d:this.b.b,t:"notifyRollback"}
this.a.a.postMessage(s,A.dA(s))},
$S:18}
A.qW.prototype={
$0(){var s=0,r=A.i(t.ha),q,p=this,o
var $async$$0=A.d(function(a,b){if(a===1)return A.e(b,r)
for(;;)switch(s){case 0:o=p.b
s=3
return A.a(o.a.gbu(),$async$$0)
case 3:q=b.gd3().iu().gbA().O(new A.qV(p.a,o))
s=1
break
case 1:return A.f(q,r)}})
return A.h($async$$0,r)},
$S:144}
A.qV.prototype={
$1(a){var s={k:a.a.a,u:a.b,r:a.c,d:this.b.b,t:"notifyUpdate"}
this.a.a.postMessage(s,A.dA(s))},
$S:50}
A.qP.prototype={
$0(){var s,r,q,p=this,o=p.a.cd(new A.fE(A.xV(p.b)),4).a
try{q=p.c
if(q!=null){s=q
o.dv(s.byteLength)
o.cG(A.b3(s,0,null),0)
q={r:null,i:p.d.i,t:"simpleSuccessResponse"}
return q}else{q=o.du()
r=new Uint8Array(q)
o.eD(r,0)
q={r:t.a.a(J.zj(r)),i:p.d.i,t:"simpleSuccessResponse"}
return q}}finally{o.eB()}},
$S:20}
A.qQ.prototype={
$0(){return this.a.eA(A.xV(B.ad[this.b.f]),0)===1},
$S:51}
A.qK.prototype={
$1(a){return a.b===this.a},
$S:147}
A.ia.prototype={
gbP(){var s=0,r=A.i(t.e6),q,p=this,o
var $async$gbP=A.d(function(a,b){if(a===1)return A.e(b,r)
for(;;)switch(s){case 0:o=p.y
s=3
return A.a(o==null?p.y=A.dP(new A.mu(p),t.H):o,$async$gbP)
case 3:o=p.z
o.toString
q=o
s=1
break
case 1:return A.f(q,r)}})
return A.h($async$gbP,r)},
gbu(){var s=0,r=A.i(t.u),q,p=this,o
var $async$gbu=A.d(function(a,b){if(a===1)return A.e(b,r)
for(;;)switch(s){case 0:o=p.x
s=3
return A.a(o==null?p.x=A.dP(new A.mt(p),t.u):o,$async$gbu)
case 3:q=b
s=1
break
case 1:return A.f(q,r)}})
return A.h($async$gbu,r)},
d5(){var s=0,r=A.i(t.H),q=this
var $async$d5=A.d(function(a,b){if(a===1)return A.e(b,r)
for(;;)switch(s){case 0:s=--q.w===0?2:3
break
case 2:s=4
return A.a(q.n(),$async$d5)
case 4:case 3:return A.f(null,r)}})
return A.h($async$d5,r)},
n(){var s=0,r=A.i(t.H),q=this,p,o,n,m,l,k,j
var $async$n=A.d(function(a,b){if(a===1)return A.e(b,r)
for(;;)switch(s){case 0:j=q.a.r
j.toString
s=2
return A.a(j,$async$n)
case 2:p=b
o=q.x
s=o!=null?3:4
break
case 3:s=5
return A.a(o,$async$n)
case 5:n=b
j=q.r
if(j!=null)j.ng()
n.n()
m=q.z
if(m!=null){j=p.a
l=$.vV()
A.zT(m)
k=l.a.get(m)
if(k==null)A.r(A.C("vfs has not been registered"))
j.a.d.dart_sqlite3_unregister_vfs(k)}case 4:j=q.Q
j=j==null?null:j.$0()
s=6
return A.a(j instanceof A.l?j:A.bK(j,t.H),$async$n)
case 6:q.f.jn()
return A.f(null,r)}})
return A.h($async$n,r)},
i3(a,b){var s,r,q,p,o=this.r,n=o==null
if(n)s=null
else{r=o.b
q=r.H(0,b)
if(q!=null)r.m(0,b,q)
s=q}if(s!=null)return new A.N(s,!0)
p=a.jh(b,!0)
if(!n){n=p.a
n=n.c.d.sqlite3_stmt_isexplain(n.b)===0}else n=!1
if(n){n=o.b
if(n.a===o.a)n.H(0,new A.b_(n,A.p(n).h("b_<1>")).gah(0)).n()
n.m(0,p.d,p)
return new A.N(p,!0)}return new A.N(p,!1)},
nm(a,b,c){var s,r,q
if(c.gk(0)===0)return a.aY(b,B.n)
else{s=null
r=null
q=this.i3(a,b)
s=q.a
r=q.b
try{s.no(new A.f6(c.giE()))}finally{if(r)s.dn()
else s.n()}}},
k9(a,b,c){var s,r=null,q=null,p=this.i3(a,b)
r=p.a
q=p.b
try{s=A.AD(r,c)
return s}finally{if(q)r.dn()
else r.n()}}}
A.mu.prototype={
$0(){var s=0,r=A.i(t.H),q=this,p,o,n,m,l,k
var $async$$0=A.d(function(a,b){if(a===1)return A.e(b,r)
for(;;)switch(s){case 0:l=q.a
k=l.d
case 2:switch(k.a){case 0:s=4
break
case 1:s=5
break
case 2:s=6
break
case 3:s=7
break
case 4:s=8
break
default:s=3
break}break
case 4:s=9
return A.a(A.of("drift_db/"+l.c,"vfs-web-"+l.b),$async$$0)
case 9:p=b
l.z=p
l.Q=p.gaG()
s=3
break
case 5:case 6:s=10
return A.a(A.ik("drift_db/"+l.c,k===B.H,"vfs-web-"+l.b),$async$$0)
case 10:o=b
l.f.f=o
n=o.a
l.z=n
l.Q=n.gaG()
s=3
break
case 7:s=11
return A.a(A.iq(l.c,"vfs-web-"+l.b,!1),$async$$0)
case 11:m=b
l.z=m
l.Q=m.gaG()
s=3
break
case 8:l.z=A.uV("vfs-web-"+l.b,null)
s=3
break
case 3:return A.f(null,r)}})
return A.h($async$$0,r)},
$S:3}
A.mt.prototype={
$0(){var s=0,r=A.i(t.u),q,p=this,o,n,m,l,k
var $async$$0=A.d(function(a,b){if(a===1)return A.e(b,r)
for(;;)switch(s){case 0:l=p.a
k=l.a.r
k.toString
s=3
return A.a(k,$async$$0)
case 3:o=b
s=4
return A.a(l.gbP(),$async$$0)
case 4:n=b
o.j6()
k=o.a
k=k.a
m=k.d.dart_sqlite3_register_vfs(k.d2(B.o.av(n.a),1),n,0)
if(m===0)A.r(A.C("could not register vfs"))
k=$.vV()
k.a.set(n,m)
s=5
return A.a(l.f.fT(new A.ms(l,o),null,t.u),$async$$0)
case 5:q=b
s=1
break
case 1:return A.f(q,r)}})
return A.h($async$$0,r)},
$S:52}
A.ms.prototype={
$0(){var s=this.a
return s.a.b.fX(this.b,"/database","vfs-web-"+s.b,s.e)},
$S:52}
A.q4.prototype={
ghV(){var s,r=this,q=r.Q
if(q===$){s=r.a.gmK().eI()
r.Q!==$&&A.vT()
r.Q=s
q=s}return q},
cv(){var s=0,r=A.i(t.H),q=1,p=[],o=[],n=this,m,l,k,j,i,h
var $async$cv=A.d(function(a,b){if(a===1){p.push(b)
s=q}for(;;)switch(s){case 0:h=new A.bN(A.bz(A.Ct(n.a),"stream",t.K))
q=2
j=v.G
case 5:s=7
return A.a(h.l(),$async$cv)
case 7:if(!b){s=6
break}m=h.gp()
s=J.z(m.t,"connect")?8:10
break
case 8:i=m.r
l=new A.dJ(i.port,i.lockName,null)
n.hn(l)
s=9
break
case 10:s=A.DR(m.t)?11:12
break
case 11:s=13
return A.a(n.iL(m),$async$cv)
case 13:k=b
j.postMessage(k.gjs())
case 12:case 9:s=5
break
case 6:o.push(4)
s=3
break
case 2:o=[1]
case 3:q=1
s=14
return A.a(h.u(),$async$cv)
case 14:s=o.pop()
break
case 4:return A.f(null,r)
case 1:return A.e(p.at(-1),r)}})
return A.h($async$cv,r)},
hn(a){var s=this,r=A.Bo(a,s.d++,s)
s.c.push(r)
r.b.a.J(new A.q5(s,r))
return r},
iL(a){return this.x.h7(new A.q6(this,a),t.p6)},
br(a){return this.o2(a)},
o2(a){var s=0,r=A.i(t.H),q=this,p,o,n,m
var $async$br=A.d(function(b,c){if(b===1)return A.e(c,r)
for(;;)switch(s){case 0:n=v.G
m=new n.URL(a,A.P(n.location).href).href
n=q.r
s=n!=null?2:4
break
case 2:p=q.w
if(p!==m)throw A.b(A.C("Workers only support a single sqlite3 wasm module, provided different URI (has "+A.q(p)+", got "+m+")"))
s=5
return A.a(t.jN.b(n)?n:A.bK(n,t.he),$async$br)
case 5:s=3
break
case 4:o=A.im(q.b.br(m),new A.q7(q),t.w,t.K)
q.r=o
s=6
return A.a(o,$async$br)
case 6:q.w=m
case 3:return A.f(null,r)}})
return A.h($async$br,r)},
nt(a,b,c,d){var s,r,q,p,o,n
for(s=this.e,r=new A.b0(s,s.r,s.e);r.l();){q=r.d
p=q.w
if(p!==0&&q.c===a&&q.d===b){q.w=p+1
return q}}r=this.f++
q="pkg-sqlite3-web-"+a
p=b===B.H||b===B.a7
o=A.nu(t.cj)
n=c===0?null:new A.nO(c,A.v1(null,null,t.N,t.fw))
n=new A.ia(this,r,a,b,d,new A.i9(q+"-outer",q,q+"-tmp",new A.dV(o),p),n)
s.m(0,r,n)
return n}}
A.q5.prototype={
$0(){var s=this.a,r=s.c
B.c.H(r,this.b)
if(r.length===0)s.a.n()
return null},
$S:0}
A.q6.prototype={
$0(){var s=0,r=A.i(t.p6),q,p=this,o,n,m,l,k,j,i,h,g,f,e,d,c,b,a
var $async$$0=A.d(function(a0,a1){if(a0===1)return A.e(a1,r)
for(;;)switch(s){case 0:d=p.b
c=d.d
s=J.z(d.t,"dedicatedCompatibilityCheck")||J.z(d.t,"dedicatedInSharedCompatibilityCheck")?3:5
break
case 3:s=6
return A.a(A.cH(),$async$$0)
case 6:o=a1
n=o.a
m=o.b
l=m
k=n
s=4
break
case 5:k=!1
l=!1
case 4:b=J.z(d.t,"dedicatedCompatibilityCheck")||J.z(d.t,"sharedCompatibilityCheck")
if(b){s=7
break}else a1=b
s=8
break
case 7:s=9
return A.a(A.kF(),$async$$0)
case 9:case 8:j=a1
i=A.bp(t.cU)
s=J.z(d.t,"sharedCompatibilityCheck")?10:12
break
case 10:h=p.a.ghV()
g=h!=null
s=g?13:14
break
case 13:d={d:c,i:0,t:"dedicatedInSharedCompatibilityCheck"}
f=A.dA(d)
n=h.a
n.postMessage(d,f)
b=A
a=A
s=15
return A.a(new A.eq(n,"message",!1,t.d4).gah(0),$async$$0)
case 15:e=b.zC(a.P(a1.data))
k=e.c
l=e.d
i.a7(0,e.a)
case 14:s=11
break
case 12:g=!1
case 11:s=k?16:17
break
case 16:b=J
s=18
return A.a(A.eS(),$async$$0)
case 18:d=b.a0(a1)
case 19:if(!d.l()){s=20
break}i.q(0,new A.N(B.am,d.gp()))
s=19
break
case 20:case 17:s=j&&c!=null?21:22
break
case 21:s=23
return A.a(A.u4(c),$async$$0)
case 23:if(a1)i.q(0,new A.N(B.an,c))
case 22:d=A.an(i,i.$ti.c)
q=new A.cT(d,g,k,l,j)
s=1
break
case 1:return A.f(q,r)}})
return A.h($async$$0,r)},
$S:149}
A.q7.prototype={
$2(a,b){this.a.r=null
throw A.b(a)},
$S:150}
A.iD.prototype={
j(a){return"LockError: "+this.a}}
A.rY.prototype={
bK(a,b,c){return this.o6(a,b,c,c)},
o6(a,b,c,d){var s=0,r=A.i(d),q,p=this,o,n,m
var $async$bK=A.d(function(e,f){if(e===1)return A.e(f,r)
for(;;)switch(s){case 0:if($.o.i(0,p)!=null)throw A.b(new A.iD("Recursive lock is not allowed"))
o=$.o
n=t.X
m=o.hN(o,null,A.bC([p,!0],n,n))
q=m.c3(m,new A.t2(p,b,a,c),c.h("0/"))
s=1
break
case 1:return A.f(q,r)}})
return A.h($async$bK,r)}}
A.rZ.prototype={
$1(a){},
$S:13}
A.t2.prototype={
$0(){return this.jW(this.d)},
jW(a){var s=0,r=A.i(a),q,p=2,o=[],n=[],m=this,l,k,j,i,h,g,f,e,d,c
var $async$$0=A.d(function(b,a0){if(b===1){o.push(a0)
s=p}for(;;)switch(s){case 0:j={}
i=m.a
h=i.a
g=j.a=!1
f=$.o
e=t.D
d=t.F
c=new A.L(new A.l(f,e),d)
i.a=c.a
p=3
s=h!=null?6:7
break
case 6:l=new A.L(new A.l(f,e),d)
h.aK(new A.t_(j,l),t.P)
f=m.b
if(f!=null)f.J(new A.t0(l))
s=8
return A.a(l.a,$async$$0)
case 8:case 7:s=9
return A.a(m.c.$0(),$async$$0)
case 9:f=a0
q=f
n=[1]
s=4
break
n.push(5)
s=4
break
case 3:n=[2]
case 4:p=2
k=new A.t3(i,c)
if(h!=null?!j.a:g)h.aK(new A.t1(k),t.P).lo()
else k.$0()
s=n.pop()
break
case 5:case 1:return A.f(q,r)
case 2:return A.e(o.at(-1),r)}})
return A.h($async$$0,r)},
$S(){return this.d.h("n<0>()")}}
A.t_.prototype={
$1(a){var s
this.a.a=!0
s=this.b
if((s.a.a&30)===0)s.L()},
$S:8}
A.t0.prototype={
$0(){var s=this.a
if((s.a.a&30)===0)s.b7(new A.bA("lock"),A.e7())},
$S:1}
A.t3.prototype={
$0(){var s=this.a,r=this.b
if(s.a===r.a)s.a=null
r.L()},
$S:0}
A.t1.prototype={
$1(a){this.a.$0()},
$S:8}
A.jb.prototype={}
A.jc.prototype={
op(a,b){return this.jl(new A.om(this,a,b),"readTransaction()",null,b)}}
A.om.prototype={
$1(a){return this.jK(a,this.c)},
jK(a,b){var s=0,r=A.i(b),q,p=this
var $async$$1=A.d(function(c,d){if(c===1)return A.e(d,r)
for(;;)switch(s){case 0:s=3
return A.a(A.eQ(a,p.b,!1,p.c),$async$$1)
case 3:q=d
s=1
break
case 1:return A.f(q,r)}})
return A.h($async$$1,r)},
$S(){return this.c.h("n<0>(aA)")}}
A.bA.prototype={
j(a){return"A call to "+this.a+" has been aborted"},
$iJ:1}
A.jp.prototype={
bw(a,b){return this.jY(a,b)},
jY(a,b){var s=0,r=A.i(t.oy),q,p=this,o
var $async$bw=A.d(function(c,d){if(c===1)return A.e(d,r)
for(;;)switch(s){case 0:s=3
return A.a(p.aC(a,b),$async$bw)
case 3:o=d
q=o.gah(o)
s=1
break
case 1:return A.f(q,r)}})
return A.h($async$bw,r)},
aR(a,b){return this.k5(a,b)},
k5(a,b){var s=0,r=A.i(t.x),q,p=this,o
var $async$aR=A.d(function(c,d){if(c===1)return A.e(d,r)
for(;;)switch(s){case 0:o=A
s=3
return A.a(p.aC(a,b),$async$aR)
case 3:q=o.A4(d)
s=1
break
case 1:return A.f(q,r)}})
return A.h($async$aR,r)},
e6(){var s=0,r=A.i(t.H),q=this
var $async$e6=A.d(function(a,b){if(a===1)return A.e(b,r)
for(;;)switch(s){case 0:s=2
return A.a(q.bx(),$async$e6)
case 2:if(!b)throw A.b(A.jd(null,null,0,"Dangling transaction detected. If you want to use BEGIN statements manually, COMMIT or ROLLBACK them before returning from writeLock.",null,null,null))
return A.f(null,r)}})
return A.h($async$e6,r)},
$iaA:1}
A.fB.prototype={
cO(){if(this.c)A.r(A.C("This context to a callback is no longer open. Make sure to await all statements on a database to avoid a context still being used after its callback has finished."))
if(this.b)throw A.b(A.C("The context from the callback was locked, e.g. due to a nested transaction."))},
bw(a,b){return this.jX(a,b)},
jX(a,b){var s=0,r=A.i(t.oy),q,p=this
var $async$bw=A.d(function(c,d){if(c===1)return A.e(d,r)
for(;;)switch(s){case 0:p.cO()
q=p.a.bw(a,b)
s=1
break
case 1:return A.f(q,r)}})
return A.h($async$bw,r)},
aC(a,b){return this.jZ(a,b)},
eF(a){return this.aC(a,B.n)},
jZ(a,b){var s=0,r=A.i(t.G),q,p=this
var $async$aC=A.d(function(c,d){if(c===1)return A.e(d,r)
for(;;)switch(s){case 0:p.cO()
s=3
return A.a(p.a.aC(a,b),$async$aC)
case 3:q=d
s=1
break
case 1:return A.f(q,r)}})
return A.h($async$aC,r)},
aR(a,b){return this.k0(a,b)},
dA(a){return this.aR(a,B.n)},
k0(a,b){var s=0,r=A.i(t.x),q,p=this
var $async$aR=A.d(function(c,d){if(c===1)return A.e(d,r)
for(;;)switch(s){case 0:p.cO()
q=p.a.aR(a,b)
s=1
break
case 1:return A.f(q,r)}})
return A.h($async$aR,r)},
$iaA:1}
A.fC.prototype={
aY(a,b){return this.nn(a,b)},
iU(a){return this.aY(a,B.n)},
nn(a,b){var s=0,r=A.i(t.G),q,p=this
var $async$aY=A.d(function(c,d){if(c===1)return A.e(d,r)
for(;;)switch(s){case 0:p.cO()
s=3
return A.a(p.a.aY(a,b),$async$aY)
case 3:q=d
s=1
break
case 1:return A.f(q,r)}})
return A.h($async$aY,r)},
b_(a,b){return this.oP(a,b,b)},
oP(a2,a3,a4){var s=0,r=A.i(a4),q,p=2,o=[],n=[],m=this,l,k,j,i,h,g,f,e,d,c,b,a,a0,a1
var $async$b_=A.d(function(a5,a6){if(a5===1){o.push(a6)
s=p}for(;;)switch(s){case 0:m.cO()
l=null
k=null
j=null
f=m.d
e=A.AH(f)
l=e.a
k=e.b
j=e.c
i=null
d=m.a
if(f===0){c=new A.cd(d.a,d.b,null)
c.d=!0}else c=d
h=c
p=4
m.b=!0
s=7
return A.a(d.aY(l,B.n),$async$b_)
case 7:i=new A.fC(f+1,h)
s=8
return A.a(a2.$1(i),$async$b_)
case 8:g=a6
s=9
return A.a(h.aY(k,B.n),$async$b_)
case 9:q=g
n=[1]
s=5
break
n.push(6)
s=5
break
case 4:p=3
a0=o.pop()
p=11
s=14
return A.a(h.aY(j,B.n),$async$b_)
case 14:p=3
s=13
break
case 11:p=10
a1=o.pop()
s=13
break
case 10:s=3
break
case 13:throw a0
n.push(6)
s=5
break
case 3:n=[2]
case 5:p=2
m.b=!1
f=i
if(f!=null)f.c=!0
s=n.pop()
break
case 6:case 1:return A.f(q,r)
case 2:return A.e(o.at(-1),r)}})
return A.h($async$b_,r)},
$iaI:1}
A.ja.prototype={
jl(a,b,c,d){return this.mu(a,null,b,d)},
jk(a,b,c){return this.jl(a,b,null,c)},
aC(a,b){return this.jk(new A.ok(a,b),"getAll()",t.G)},
aR(a,b){return this.jk(new A.ol(a,b),"getOptional()",t.x)},
dA(a){return this.aR(a,B.n)},
$iaA:1,
$iaI:1}
A.ok.prototype={
$1(a){return this.jI(a)},
jI(a){var s=0,r=A.i(t.G),q,p=this
var $async$$1=A.d(function(b,c){if(b===1)return A.e(c,r)
for(;;)switch(s){case 0:q=a.aC(p.a,p.b)
s=1
break
case 1:return A.f(q,r)}})
return A.h($async$$1,r)},
$S:151}
A.ol.prototype={
$1(a){return this.jJ(a)},
jJ(a){var s=0,r=A.i(t.x),q,p=this
var $async$$1=A.d(function(b,c){if(b===1)return A.e(c,r)
for(;;)switch(s){case 0:q=a.aR(p.a,p.b)
s=1
break
case 1:return A.f(q,r)}})
return A.h($async$$1,r)},
$S:152}
A.I.prototype={
D(a,b){if(b==null)return!1
return b instanceof A.I&&B.b_.bH(b.a,this.a)},
gv(a){return A.Ap(this.a)},
j(a){return"UpdateNotification<"+this.a.j(0)+">"},
cF(a){return new A.I(this.a.cF(a.a))},
fA(a){var s
for(s=this.a,s=s.gA(s);s.l();)if(a.W(0,s.gp().toLowerCase()))return!0
return!1}}
A.pq.prototype={
$2(a,b){return a.cF(b)},
$S:153}
A.pp.prototype={
$1(a){return new A.ce(new A.po(this.a),a,A.p(a).h("ce<B.T>"))},
$S:154}
A.po.prototype={
$1(a){return a.fA(this.a)},
$S:155}
A.tV.prototype={
$1(a){var s,r,q,p,o=this,n={}
n.a=n.b=null
n.c=!1
s=new A.tW(n,a)
r=A.xe()
q=new A.tX(n,a,s,r)
r.b=new A.tR(n,o.a,q)
p=o.c.az(new A.tY(n,o.b,q,o.f),new A.tZ(s,a),new A.u_(s,a))
a.e=new A.tS(n)
a.f=new A.tT(n,r,q)
a.r=new A.tU(n,p)
a.q(0,o.d)
r.dP().$0()},
$S(){return this.f.h("~(bY<0>)")}}
A.tW.prototype={
$0(){var s,r=this.a,q=r.b
if(q!=null){r.b=null
this.b.mC(q)
s=r.a
if(s!=null)s.u()
r.a=null
return!0}else return!1},
$S:51}
A.tX.prototype={
$0(){var s,r,q=this,p=q.a
if(p.a==null){s=q.b
r=s.b
s=!((r&1)!==0?(s.ga6().e&4)!==0:(r&2)===0)}else s=!1
if(s)if(q.c.$0()){s=q.b
r=s.b
if((r&1)!==0?(s.ga6().e&4)!==0:(r&2)===0)p.c=!0
else q.d.dP().$0()}},
$S:0}
A.tR.prototype={
$0(){var s=this.a
s.a=A.jk(this.b,new A.tQ(s,this.c))},
$S:0}
A.tQ.prototype={
$0(){this.a.a=null
this.b.$0()},
$S:0}
A.tY.prototype={
$1(a){var s,r=this.a,q=r.b
A:{if(q==null){s=a
break A}s=this.b.$2(q,a)
break A}r.b=s
this.c.$0()},
$S(){return this.d.h("~(0)")}}
A.u_.prototype={
$2(a,b){this.a.$0()
this.b.mz(a,b)},
$S:5}
A.tZ.prototype={
$0(){this.a.$0()
this.b.iM()},
$S:0}
A.tS.prototype={
$0(){var s=this.a,r=s.a,q=r==null
s.c=!q
if(!q)r.u()
s.a=null},
$S:0}
A.tT.prototype={
$0(){if(this.a.c)this.b.dP().$0()
else this.c.$0()},
$S:0}
A.tU.prototype={
$0(){var s=0,r=A.i(t.H),q,p=this,o
var $async$$0=A.d(function(a,b){if(a===1)return A.e(b,r)
for(;;)switch(s){case 0:o=p.a.a
if(o!=null)o.u()
q=p.b.u()
s=1
break
case 1:return A.f(q,r)}})
return A.h($async$$0,r)},
$S:3}
A.pf.prototype={
$0(){this.a.pz()},
$S:1}
A.pd.prototype={
$1(a){this.a.q(0,a.b)},
$S:50}
A.pa.prototype={
$0(){var s,r,q,p,o,n,m,l,k,j,i
for(s=this.a,r=s.length,q=this.b,p=t.N,o=0;o<s.length;s.length===r||(0,A.a6)(s),++o){n=s[o]
n.b.a7(0,q)
m=n.a
l=m.b
k=(l&1)!==0
if(!(k?(m.ga6().e&4)!==0:(l&2)===0)){j=n.b
if(j.a!==0){if(l>=4)A.r(m.aq())
if(k)m.a1(j)
else if((l&3)===0){m=m.bW()
j=new A.bu(j)
i=m.c
if(i==null)m.b=m.c=j
else{i.sbs(j)
m.c=j}}n.b=A.bp(p)}}}q.aF(0)},
$S:0}
A.pb.prototype={
$0(){this.a.aF(0)},
$S:0}
A.p7.prototype={
$1(a){var s,r,q=this,p=q.b
p.push(a)
if(p.length===1){p=q.c
s=p.iu()
r=s.w
s=r==null?s.w=s.hP(!0):r
q.a.a=A.u([s.O(q.d),p.eX().gbA().O(new A.p8(q.e)),p.eX().gbA().O(new A.p9(q.f))],t.bO)}},
$S:53}
A.p8.prototype={
$1(a){return this.a.$0()},
$S:18}
A.p9.prototype={
$1(a){return this.a.$0()},
$S:18}
A.pe.prototype={
$1(a){var s,r,q=this.b
B.c.H(q,a)
if(q.length===0)for(q=this.a.a,s=q.length,r=0;r<q.length;q.length===s||(0,A.a6)(q),++r)q[r].u()},
$S:53}
A.pc.prototype={
$1(a){var s=new A.du(a,A.bp(t.N))
this.a.$1(s)
a.f=s.gmA()
a.r=new A.p6(this.b,s)},
$S:157}
A.p6.prototype={
$0(){return this.a.$1(this.b)},
$S:0}
A.du.prototype={
mB(){var s=this.b
if(s.a!==0){this.a.q(0,s)
this.b=A.bp(t.N)}}}
A.jw.prototype={
bx(){var s=0,r=A.i(t.y),q,p=this,o,n
var $async$bx=A.d(function(a,b){if(a===1)return A.e(b,r)
for(;;)switch(s){case 0:n=A
s=3
return A.a(p.a.aX({rawKind:"getAutoCommit"}),$async$bx)
case 3:o=n.vw(b)
if(o==null)o=null
q=o===!0
s=1
break
case 1:return A.f(q,r)}})
return A.h($async$bx,r)},
mu(a,b,c,d){return this.bZ(new A.pM(a,d),b,c,d)},
b_(a,b){return this.lw(new A.pP(a,b),null,b)},
e_(a,b,c,d){return this.mw(a,b,c,d,d)},
mv(a,b,c){return this.e_(a,b,null,c)},
mw(a,b,c,d,e){var s=0,r=A.i(e),q,p=this
var $async$e_=A.d(function(f,g){if(f===1)return A.e(g,r)
for(;;)switch(s){case 0:s=3
return A.a(p.bZ(new A.pN(a,d),b,c,d),$async$e_)
case 3:q=g
s=1
break
case 1:return A.f(q,r)}})
return A.h($async$e_,r)},
bZ(a,b,c,d){return this.lx(a,b,c,d,d)},
lw(a,b,c){return this.bZ(a,b,null,c)},
lx(a,b,c,d,e){var s=0,r=A.i(e),q,p=this,o,n
var $async$bZ=A.d(function(f,g){if(f===1)return A.e(g,r)
for(;;)switch(s){case 0:n=p.b
s=n!=null?3:5
break
case 3:s=6
return A.a(n.bK(new A.pK(p,a,d),b,d),$async$bZ)
case 6:q=g
s=1
break
s=4
break
case 5:o=p.a.cD(new A.pL(p,a,d),b,d)
s=7
return A.a(A.Cu(o,c==null?"lock":c,d),$async$bZ)
case 7:q=g
s=1
break
case 4:case 1:return A.f(q,r)}})
return A.h($async$bZ,r)},
$ivd:1}
A.pM.prototype={
$1(a){return A.oc(a,this.a,this.b)},
$S(){return this.b.h("n<0>(cd)")}}
A.pP.prototype={
$1(a){var s=this.b
return A.fD(a,new A.pO(this.a,s),s)},
$S(){return this.b.h("n<0>(cd)")}}
A.pO.prototype={
$1(a){return this.jQ(a,this.b)},
jQ(a,b){var s=0,r=A.i(b),q,p=this
var $async$$1=A.d(function(c,d){if(c===1)return A.e(d,r)
for(;;)switch(s){case 0:s=3
return A.a(a.b_(p.a,p.b),$async$$1)
case 3:q=d
s=1
break
case 1:return A.f(q,r)}})
return A.h($async$$1,r)},
$S(){return this.b.h("n<0>(aI)")}}
A.pN.prototype={
$1(a){return A.fD(a,this.a,this.b)},
$S(){return this.b.h("n<0>(cd)")}}
A.pK.prototype={
$0(){return this.jP(this.c)},
jP(a){var s=0,r=A.i(a),q,p=this
var $async$$0=A.d(function(b,c){if(b===1)return A.e(c,r)
for(;;)switch(s){case 0:s=3
return A.a(p.b.$1(new A.cd(p.a,null,null)),$async$$0)
case 3:q=c
s=1
break
case 1:return A.f(q,r)}})
return A.h($async$$0,r)},
$S(){return this.c.h("n<0>()")}}
A.pL.prototype={
$1(a){return this.jO(a,this.c)},
jO(a,b){var s=0,r=A.i(b),q,p=this
var $async$$1=A.d(function(c,d){if(c===1)return A.e(d,r)
for(;;)switch(s){case 0:s=3
return A.a(p.b.$1(new A.cd(p.a,a,null)),$async$$1)
case 3:q=d
s=1
break
case 1:return A.f(q,r)}})
return A.h($async$$1,r)},
$S(){return this.c.h("n<0>(c)")}}
A.cd.prototype={
aC(a,b){return this.k_(a,b)},
k_(a,b){var s=0,r=A.i(t.G),q,p=this
var $async$aC=A.d(function(c,d){if(c===1)return A.e(d,r)
for(;;)switch(s){case 0:q=A.x_(p.c,"getAll",new A.tm(p,a,b),b,a,t.G)
s=1
break
case 1:return A.f(q,r)}})
return A.h($async$aC,r)},
bx(){var s=0,r=A.i(t.y),q,p=this
var $async$bx=A.d(function(a,b){if(a===1)return A.e(b,r)
for(;;)switch(s){case 0:q=p.a.bx()
s=1
break
case 1:return A.f(q,r)}})
return A.h($async$bx,r)},
aY(a,b){return A.x_(this.c,"execute",new A.tk(this,a,b),b,a,t.G)}}
A.tm.prototype={
$0(){var s=0,r=A.i(t.G),q,p=this
var $async$$0=A.d(function(a,b){if(a===1)return A.e(b,r)
for(;;)switch(s){case 0:s=3
return A.a(A.kK(new A.tl(p.a,p.b,p.c),t.G),$async$$0)
case 3:q=b
s=1
break
case 1:return A.f(q,r)}})
return A.h($async$$0,r)},
$S:15}
A.tl.prototype={
$0(){var s=0,r=A.i(t.G),q,p=this,o
var $async$$0=A.d(function(a,b){if(a===1)return A.e(b,r)
for(;;)switch(s){case 0:o=p.a
s=3
return A.a(o.a.a.cI(p.b,o.d,p.c,o.b),$async$$0)
case 3:q=b.c
s=1
break
case 1:return A.f(q,r)}})
return A.h($async$$0,r)},
$S:15}
A.tk.prototype={
$0(){return A.kK(new A.tj(this.a,this.b,this.c),t.G)},
$S:15}
A.tj.prototype={
$0(){var s=0,r=A.i(t.G),q,p=this,o
var $async$$0=A.d(function(a,b){if(a===1)return A.e(b,r)
for(;;)switch(s){case 0:o=p.a
s=3
return A.a(o.a.a.cI(p.b,o.d,p.c,o.b),$async$$0)
case 3:q=b.c
s=1
break
case 1:return A.f(q,r)}})
return A.h($async$$0,r)},
$S:15}
A.tI.prototype={
$2(a,b){return A.ig(new A.bA(this.a),b)},
$S:159}
A.hZ.prototype={
goE(){var s=t.d4,r=s.h("aK<B.T,I?>"),q=r.h("ce<B.T>")
return new A.cQ(new A.ce(new A.lb(),new A.aK(new A.lc(),new A.eq(this.b,"message",!1,s),r),q),q.h("cQ<B.T,I>"))},
ap(a){this.b.postMessage(A.Bm(a))}}
A.lc.prototype={
$1(a){var s,r,q=A.P(a.data)
if(J.z(q.a,0)){s=t.c.a(q.b)
r=t.k.b(s)?s:new A.ae(s,A.a5(s).h("ae<1,j>"))
return new A.I(J.dE(r,new A.la(),t.N).dt(0))}else return null},
$S:161}
A.la.prototype={
$1(a){return a},
$S:14}
A.lb.prototype={
$1(a){return a!=null},
$S:162}
A.qE.prototype={
$1(a){return a},
$S:14}
A.bQ.prototype={
aE(){return"CustomDatabaseMessageKind."+this.b}}
A.jq.prototype={
fI(a){var s=0,r=A.i(t.X),q,p=this,o,n
var $async$fI=A.d(function(b,c){if(b===1)return A.e(c,r)
for(;;)switch(s){case 0:A.P(a)
if(A.mB(B.ae,a.rawKind)===B.F){o=a.rawParameters
o=B.c.b9(o,new A.pl(),t.N).dt(0)
n=p.b.i(0,a.rawSql)
if(n!=null)n.q(0,new A.I(o))}q=null
s=1
break
case 1:return A.f(q,r)}})
return A.h($async$fI,r)},
oF(a){var s=null,r=B.b.j(this.a++),q=A.bG(s,s,s,s,!1,t.d)
this.b.m(0,r,q)
q.d=new A.pm(a,r)
q.r=new A.pn(this,a,r)
return new A.a4(q,A.p(q).h("a4<1>"))}}
A.pl.prototype={
$1(a){return A.ak(a)},
$S:35}
A.pm.prototype={
$0(){this.a.aX(A.uQ(B.E,this.b,[!0]))},
$S:0}
A.pn.prototype={
$0(){var s=this.c
this.b.aX(A.uQ(B.E,s,[!1]))
this.a.b.H(0,s)},
$S:1}
A.pS.prototype={
bK(a,b,c){if("locks" in v.G.navigator)return this.d1(a,b,c)
else return this.a.bK(a,b,c)},
o5(a,b){return this.bK(a,null,b)},
d1(a,b,c){return this.mn(a,b,c,c)},
mn(a,b,c,d){var s=0,r=A.i(d),q,p=2,o=[],n=[],m=this,l,k
var $async$d1=A.d(function(e,f){if(e===1){o.push(f)
s=p}for(;;)switch(s){case 0:s=3
return A.a(m.lh(b),$async$d1)
case 3:k=f
p=4
s=7
return A.a(a.$0(),$async$d1)
case 7:l=f
q=l
n=[1]
s=5
break
n.push(6)
s=5
break
case 4:n=[2]
case 5:p=2
k.a.L()
s=n.pop()
break
case 6:case 1:return A.f(q,r)
case 2:return A.e(o.at(-1),r)}})
return A.h($async$d1,r)},
lh(a){var s,r=new A.l($.o,t.nI),q=new A.L(r,t.aP),p=v.G,o=new p.AbortController()
if(a!=null)a.J(new A.pU(this,q,o))
s={}
s.signal=o.signal
A.aq(p.navigator.locks.request(this.b,s,A.by(new A.pW(q))),t.X).iK(new A.pV())
return r}}
A.pU.prototype={
$0(){var s=this.b
if((s.a.a&30)===0){s.ac(new A.bA("getWebLock("+this.a.b+")"))
this.c.abort("aborted in Dart")}},
$S:1}
A.pW.prototype={
$1(a){var s=new A.l($.o,t.D),r=new A.L(s,t.F),q=this.a
if((q.a.a&30)===0)q.V(new A.fh(r))
else r.L()
return A.wm(s)},
$S:47}
A.pV.prototype={
$1(a){return null},
$S:10}
A.fh.prototype={}
A.kZ.prototype={
fX(a,b,c,d){return this.oh(a,b,c,d)},
oh(a,b,c,d){var s=0,r=A.i(t.u),q,p,o,n,m,l
var $async$fX=A.d(function(e,f){if(e===1)return A.e(f,r)
for(;;)switch(s){case 0:p=d==null?null:A.P(d)
o=a.of(b,p!=null&&p.useMultipleCiphersVfs?"multipleciphers-"+c:c)
n=A.c2(!1,t.d)
m=A.u([],t.a6)
l=A.wZ(o)
m.push(new A.aK(A.yE(),l,l.$ti.h("aK<B.T,I>")).O(n.gc4(n)))
q=new A.hT(o,n,m,A.S(t.eg,t.fK))
s=1
break
case 1:return A.f(q,r)}})
return A.h($async$fX,r)},
cr(a,b){throw A.b(A.vb(null))}}
A.hT.prototype={
lV(a,b){if(!a.a){a.a=!0
b.b.a.aK(new A.l_(a),t.P)}},
n(){var s,r,q,p=this
p.kr()
for(s=p.c,r=s.length,q=0;q<s.length;s.length===r||(0,A.a6)(s),++q)s[q].u()
p.b.n()
s=p.d
if(s!=null)s.b.close()},
cr(a,b){return this.nD(a,b)},
nD(a,b){var s=0,r=A.i(t.X),q,p=this,o,n,m,l,k,j,i
var $async$cr=A.d(function(c,d){if(c===1)return A.e(d,r)
for(;;)switch(s){case 0:i=A.P(b.a)
case 3:switch(A.mB(B.ae,i.rawKind).a){case 0:s=5
break
case 4:s=6
break
case 1:s=7
break
case 2:s=8
break
case 3:s=9
break
case 5:s=10
break
default:s=4
break}break
case 5:case 6:throw A.b(A.Q("This is a response, not a request"))
case 7:o=p.a.b
q=o.a.d.sqlite3_get_autocommit(o.b)!==0
s=1
break
case 8:s=11
return A.a(b.c.$1$1(new A.l0(p,i),t.P),$async$cr)
case 11:s=4
break
case 9:o=i.rawParameters
n=A.aV(o[0])
o=i.rawSql
m=p.e.cC(a,A.Ef())
if(n){m.h4()
p.lV(m,a)
l=A.xe()
k=p.b
l.b=m.b=new A.ao(k,A.p(k).h("ao<1>")).O(new A.l1(l,a,o))}else m.h4()
s=4
break
case 10:o=i.name
if(p.d==null){j=p.d=new A.hZ(new v.G.BroadcastChannel("sqlite3_async_updates/"+o))
o=p.c
k=A.wZ(p.a)
o.push(new A.aK(A.yE(),k,k.$ti.h("aK<B.T,I>")).O(j.gkb()))
k=p.b
o.push(j.goE().O(k.gc4(k)))}s=4
break
case 4:q={rawKind:"ok"}
s=1
break
case 1:return A.f(q,r)}})
return A.h($async$cr,r)},
gd3(){return this.a}}
A.l_.prototype={
$1(a){this.a.h4()},
$S:8}
A.l0.prototype={
$0(){var s,r,q,p,o,n,m,l=null,k=this.b
if(k.requireTransaction){q=this.a.a.b
q=q.a.d.sqlite3_get_autocommit(q.b)!==0}else q=!1
if(q)throw A.b(A.jd(A.Aa(A.ud(k,"rawSql")),l,0,"Transaction rolled back by earlier statement. Cannot execute",l,l,l))
s=this.a.a.on(k.rawSql)
try{k=k.parameters
k=J.a0(t.ip.b(k)?k:new A.ae(k,A.a5(k).h("ae<1,v>")))
while(k.l()){r=k.gp()
q=s
p=r
o=p.parameters
p=p.parameterTypes
p.toString
n=new Uint8Array(p,0)
if(q.r||q.b.r)A.r(A.C(u.f))
if(!q.f){m=q.a
m.c.d.sqlite3_reset(m.b)
q.f=!0}q.hs(new A.f6(new A.cj(o,p,n).giE()))
q.hJ()}}finally{s.n()}},
$S:1}
A.l1.prototype={
$1(a){var s=this.a.dP(),r=a.a
r=A.an(r,A.p(r).c)
s.aJ(this.b.aX(A.uQ(B.F,this.c,r)))},
$S:36}
A.em.prototype={
h4(){var s=this.b
if(s!=null){this.b=null
s.u()}}}
A.jh.prototype={
gdD(){return A.ak(this.c)}}
A.oT.prototype={
gfS(){var s=this
if(s.c!==s.e)s.d=null
return s.d},
eH(a){var s,r=this,q=r.d=J.zm(a,r.b,r.c)
r.e=r.c
s=q!=null
if(s)r.e=r.c=q.gC()
return s},
iW(a,b){var s
if(this.eH(a))return
if(b==null)if(a instanceof A.fl)b="/"+a.a+"/"
else{s=J.bb(a)
s=A.hH(s,"\\","\\\\")
b='"'+A.hH(s,'"','\\"')+'"'}this.hK(b)},
d6(a){return this.iW(a,null)},
np(){if(this.c===this.b.length)return
this.hK("no more input")},
nl(a,b,c){var s,r,q,p,o,n=this.b
if(c<0)A.r(A.ay("position must be greater than or equal to 0."))
else if(c>n.length)A.r(A.ay("position must be less than or equal to the string length."))
s=c+b>n.length
if(s)A.r(A.ay("position plus length must not go beyond the end of the string."))
s=this.a
r=A.u([0],t.t)
q=n.length
p=new A.oh(s,r,new Uint32Array(q))
p.kB(new A.bn(n),s)
o=c+b
if(o>q)A.r(A.ay("End "+o+u.D+p.gk(0)+"."))
else if(c<0)A.r(A.ay("Start may not be negative, was "+c+"."))
throw A.b(new A.jh(n,a,new A.es(p,c,o)))},
hK(a){this.nl("expected "+a+".",0,this.c)}}
A.ea.prototype={
gk(a){return this.b},
i(a,b){if(b>=this.b)throw A.b(A.wo(b,this))
return this.a[b]},
m(a,b,c){var s
if(b>=this.b)throw A.b(A.wo(b,this))
s=this.a
s.$flags&2&&A.A(s)
s[b]=c},
sk(a,b){var s,r,q,p,o=this,n=o.b
if(b<n)for(s=o.a,r=s.$flags|0,q=b;q<n;++q){r&2&&A.A(s)
s[q]=0}else{n=o.a.length
if(b>n){if(n===0)p=new Uint8Array(b)
else p=o.f_(b)
B.e.aj(p,0,o.b,o.a)
o.a=p}}o.b=b},
mk(a){var s,r=this,q=r.b
if(q===r.a.length)r.hT(q)
q=r.a
s=r.b++
q.$flags&2&&A.A(q)
q[s]=a},
q(a,b){var s,r=this,q=r.b
if(q===r.a.length)r.hT(q)
q=r.a
s=r.b++
q.$flags&2&&A.A(q)
q[s]=b},
ho(a,b,c){var s,r,q
if(t.j.b(a))c=c==null?J.aL(a):c
if(c!=null){this.lq(this.b,a,b,c)
return}for(s=J.a0(a),r=0;s.l();){q=s.gp()
if(r>=b)this.mk(q);++r}if(r<b)throw A.b(A.C("Too few elements"))},
lq(a,b,c,d){var s,r,q,p,o=this
if(t.j.b(b)){s=J.aa(b)
if(c>s.gk(b)||d>s.gk(b))throw A.b(A.C("Too few elements"))}r=d-c
q=o.b+r
o.la(q)
s=o.a
p=a+r
B.e.R(s,p,o.b+r,s,a)
B.e.R(o.a,a,p,b,c)
o.b=q},
la(a){var s,r=this
if(a<=r.a.length)return
s=r.f_(a)
B.e.aj(s,0,r.b,r.a)
r.a=s},
f_(a){var s=this.a.length*2
if(a!=null&&s<a)s=a
else if(s<8)s=8
return new Uint8Array(s)},
hT(a){var s=this.f_(null)
B.e.aj(s,0,a,this.a)
this.a=s},
R(a,b,c,d,e){var s=this.b
if(c>s)throw A.b(A.ab(c,0,s,null,null))
s=this.a
if(d instanceof A.bd)B.e.R(s,b,c,d.a,e)
else B.e.R(s,b,c,d,e)},
aj(a,b,c,d){return this.R(0,b,c,d,0)}}
A.jX.prototype={}
A.bd.prototype={}
A.uR.prototype={}
A.eq.prototype={
gaw(){return!0},
B(a,b,c,d){return A.aC(this.a,this.b,a,!1,this.$ti.c)},
O(a){return this.B(a,null,null,null)},
az(a,b,c){return this.B(a,null,b,c)},
bq(a,b,c){return this.B(a,b,c,null)}}
A.er.prototype={
u(){var s=this,r=A.mM(null,t.H)
if(s.b==null)return r
s.fq()
s.d=s.b=null
return r},
bt(a){var s,r=this
if(r.b==null)throw A.b(A.C("Subscription has been canceled."))
r.fq()
s=A.yc(new A.rc(a),t.m)
s=s==null?null:A.by(s)
r.d=s
r.fo()},
dj(a){},
aJ(a){var s=this
if(s.b==null)return;++s.a
s.fq()
if(a!=null)a.J(s.gbN())},
ai(){return this.aJ(null)},
am(){var s=this
if(s.b==null||s.a<=0)return;--s.a
s.fo()},
fo(){var s=this,r=s.d
if(r!=null&&s.a<=0)s.b.addEventListener(s.c,r,!1)},
fq(){var s=this.d
if(s!=null)this.b.removeEventListener(this.c,s,!1)},
$iac:1}
A.rb.prototype={
$1(a){return this.a.$1(a)},
$S:2}
A.rc.prototype={
$1(a){return this.a.$1(a)},
$S:2};(function aliases(){var s=J.cn.prototype
s.kn=s.j
s=A.aZ.prototype
s.kj=s.j7
s.kk=s.j8
s.km=s.ja
s.kl=s.j9
s=A.c9.prototype
s.ks=s.ak
s=A.av.prototype
s.bS=s.N
s.eK=s.aa
s.hl=s.Z
s=A.cb.prototype
s.kt=s.hC
s.ku=s.hQ
s.kv=s.ig
s=A.y.prototype
s.hk=s.R
s=A.af.prototype
s.hj=s.bk
s=A.hs.prototype
s.kw=s.n
s=A.hW.prototype
s.hi=s.ns
s=A.e5.prototype
s.kp=s.a_
s.ko=s.D
s=A.cy.prototype
s.kr=s.n
s=A.I.prototype
s.kq=s.fA})();(function installTearOffs(){var s=hunkHelpers._static_2,r=hunkHelpers._instance_0u,q=hunkHelpers._instance_1u,p=hunkHelpers.installInstanceTearOff,o=hunkHelpers._static_1,n=hunkHelpers._static_0,m=hunkHelpers._instance_1i,l=hunkHelpers._instance_2u,k=hunkHelpers.installStaticTearOff
s(J,"CC","A7",31)
var j
r(j=A.dG.prototype,"ge4","u",21)
q(j,"gkN","kO",4)
p(j,"gem",0,0,null,["$1","$0"],["aJ","ai"],54,0,0)
r(j,"gbN","am",0)
o(A,"CP","CS",23)
o(A,"Dh","Ba",9)
o(A,"Di","Bb",9)
o(A,"Dj","Bc",9)
o(A,"Dk","CU",17)
n(A,"ye","D8",0)
o(A,"Dl","CV",13)
s(A,"Dm","CX",5)
n(A,"u2","CW",0)
r(j=A.dj.prototype,"gcS","b1",0)
r(j,"gcT","b2",0)
m(j=A.c9.prototype,"gc4","q",4)
r(j,"gaG","n",3)
q(j,"geN","N",4)
l(j,"gdG","aa",5)
r(j,"geT","Z",0)
p(A.dk.prototype,"gmJ",0,1,null,["$2","$1"],["b7","ac"],45,0,0)
l(A.l.prototype,"geY","kZ",5)
m(j=A.cB.prototype,"gc4","q",4)
p(j,"gfu",0,1,null,["$2","$1"],["af","my"],45,0,0)
r(j,"gaG","n",21)
q(j,"geN","N",4)
l(j,"gdG","aa",5)
r(j,"geT","Z",0)
r(j=A.cA.prototype,"gcS","b1",0)
r(j,"gcT","b2",0)
p(j=A.av.prototype,"gem",0,0,null,["$1","$0"],["aJ","ai"],44,0,0)
r(j,"gbN","am",0)
r(j,"ge4","u",21)
r(j,"gcS","b1",0)
r(j,"gcT","b2",0)
p(j=A.ep.prototype,"gem",0,0,null,["$1","$0"],["aJ","ai"],44,0,0)
r(j,"gbN","am",0)
r(j,"ge4","u",21)
r(j,"gi1","lL",0)
q(j=A.bN.prototype,"glD","lE",4)
l(j,"glH","lI",5)
r(j,"glF","lG",0)
r(j=A.et.prototype,"gcS","b1",0)
r(j,"gcT","b2",0)
q(j,"gf7","f8",4)
l(j,"gfb","fc",107)
r(j,"gf9","fa",0)
r(j=A.eB.prototype,"gcS","b1",0)
r(j,"gcT","b2",0)
q(j,"gf7","f8",4)
l(j,"gfb","fc",5)
r(j,"gf9","fa",0)
s(A,"vJ","Cp",25)
o(A,"vK","Cq",27)
s(A,"Dq","Ae",31)
o(A,"Dt","Cr",48)
o(A,"Ds","BD",165)
m(j=A.jK.prototype,"gc4","q",4)
r(j,"gaG","n",0)
o(A,"yh","DI",27)
s(A,"yg","DH",25)
o(A,"Du","B1",14)
k(A,"DX",2,null,["$1$2","$2"],["yp",function(a,b){return A.yp(a,b,t.q)}],166,0)
r(j=A.fG.prototype,"glJ","lK",0)
r(j,"gmg","mh",0)
r(j,"gmi","mj",0)
r(j,"gmf","ik",39)
l(j=A.f7.prototype,"gnk","bH",25)
q(j,"gnP","fN",27)
q(j,"gnV","nW",17)
o(A,"Do","zv",14)
o(A,"DO","A3",167)
o(A,"E8","Bn",168)
o(A,"E9","Ay",169)
r(A.ke.prototype,"gnq","iX",0)
r(A.ci.prototype,"goa","fU",0)
r(A.jy.prototype,"gaG","n",3)
q(A.iZ.prototype,"goG","oH",19)
q(j=A.i8.prototype,"go8","o9",6)
l(j,"go3","o4",102)
p(j,"gpc",0,5,null,["$5"],["pd"],103,0,0)
p(j,"goY",0,3,null,["$3"],["oZ"],104,0,0)
p(j,"goQ",0,4,null,["$4"],["oR"],37,0,0)
p(j,"gp8",0,4,null,["$4"],["p9"],37,0,0)
p(j,"gpe",0,3,null,["$3"],["pf"],106,0,0)
l(j,"gpj","pk",38)
l(j,"goW","oX",38)
q(j,"goU","oV",28)
p(j,"gpg",0,4,null,["$4"],["ph"],40,0,0)
p(j,"gpr",0,4,null,["$4"],["ps"],40,0,0)
l(j,"gpn","po",110)
l(j,"gpl","pm",12)
l(j,"gp6","p7",12)
l(j,"gpa","pb",12)
l(j,"gpp","pq",12)
l(j,"goS","oT",12)
q(j,"geC","p_",28)
p(j,"gp0",0,3,null,["$3"],["p5"],112,0,0)
q(j,"geE","pi",28)
q(j,"gn2","n3",9)
q(j,"gmY","mZ",143)
p(j,"gn0",0,5,null,["$5"],["n1"],114,0,0)
p(j,"gn8",0,4,null,["$4"],["n9"],29,0,0)
p(j,"gnc",0,4,null,["$4"],["nd"],29,0,0)
p(j,"gna",0,4,null,["$4"],["nb"],29,0,0)
l(j,"gne","nf",55)
l(j,"gn6","n7",55)
p(j,"gn4",0,5,null,["$5"],["n5"],117,0,0)
l(j,"gmW","mX",118)
l(j,"gmU","mV",119)
p(j,"gmS",0,3,null,["$3"],["mT"],120,0,0)
r(j=A.cl.prototype,"gaG","n",3)
r(j,"gnu","nv",3)
r(A.e3.prototype,"gaG","n",0)
q(A.jz.prototype,"gj2","fH",2)
r(A.i9.prototype,"glm","ln",0)
q(A.cj.prototype,"giE","iF",138)
q(A.ek.prototype,"gj2","fH",2)
o(A,"yE","AV",170)
r(A.du.prototype,"gmA","mB",0)
q(A.hZ.prototype,"gkb","ap",36)
q(A.jq.prototype,"gnL","fI",163)
n(A,"Ef","Bp",113)
r(j=A.er.prototype,"ge4","u",3)
p(j,"gem",0,0,null,["$1","$0"],["aJ","ai"],54,0,0)
r(j,"gbN","am",0)})();(function inheritance(){var s=hunkHelpers.mixin,r=hunkHelpers.inherit,q=hunkHelpers.inheritMany
r(A.k,null)
q(A.k,[A.v_,J.W,A.fA,J.dF,A.B,A.dG,A.m,A.i2,A.cR,A.F,A.V,A.y,A.od,A.as,A.cp,A.eg,A.ih,A.ji,A.j3,A.ic,A.jx,A.iM,A.fe,A.jn,A.fJ,A.hj,A.f1,A.eu,A.cu,A.pg,A.iO,A.fa,A.hq,A.ns,A.d_,A.b0,A.iC,A.fl,A.ey,A.jC,A.fI,A.t9,A.jL,A.ku,A.bq,A.jT,A.tg,A.te,A.fX,A.jE,A.ha,A.kp,A.a2,A.av,A.c9,A.jj,A.bL,A.dk,A.bg,A.l,A.jD,A.je,A.cB,A.kq,A.jF,A.fW,A.jO,A.r7,A.ez,A.ep,A.bN,A.h6,A.tu,A.tt,A.tv,A.c7,A.dh,A.q9,A.jU,A.rR,A.ew,A.k0,A.aG,A.kt,A.fr,A.k1,A.jg,A.i5,A.af,A.ln,A.qy,A.i4,A.dl,A.rM,A.ta,A.kw,A.cF,A.az,A.jR,A.bR,A.bS,A.r8,A.iP,A.fF,A.jQ,A.aS,A.ir,A.K,A.D,A.ko,A.Z,A.hz,A.ps,A.bh,A.ii,A.vf,A.iN,A.rG,A.rH,A.id,A.fS,A.fG,A.eC,A.R,A.f7,A.eF,A.ex,A.iE,A.iL,A.jo,A.kV,A.bP,A.hV,A.hW,A.l9,A.fs,A.co,A.dT,A.dU,A.lR,A.oU,A.nJ,A.iR,A.hL,A.cr,A.f5,A.f4,A.dZ,A.db,A.cY,A.I,A.dH,A.ly,A.ca,A.fq,A.dN,A.lx,A.fP,A.lV,A.mw,A.fc,A.dI,A.f8,A.f_,A.fg,A.fN,A.nl,A.fK,A.lw,A.aJ,A.dL,A.ei,A.oE,A.qd,A.cs,A.fR,A.fM,A.ff,A.f0,A.ke,A.vn,A.p3,A.ci,A.e9,A.fV,A.ho,A.h3,A.h0,A.jy,A.nY,A.iZ,A.i3,A.r9,A.md,A.nN,A.oh,A.j6,A.e5,A.mS,A.aP,A.bv,A.bs,A.j9,A.b5,A.d9,A.me,A.cC,A.oj,A.cS,A.aB,A.hX,A.lX,A.ki,A.kf,A.ng,A.f6,A.c5,A.fE,A.pH,A.pC,A.pJ,A.pI,A.dg,A.cx,A.i8,A.dm,A.pD,A.l2,A.h9,A.rd,A.k2,A.jW,A.rT,A.px,A.dJ,A.o9,A.eZ,A.jM,A.iY,A.mc,A.i7,A.cy,A.ij,A.mR,A.bU,A.i9,A.dV,A.cT,A.nO,A.d5,A.r6,A.ts,A.r4,A.hr,A.el,A.ia,A.q4,A.rY,A.ja,A.bA,A.jp,A.fB,A.du,A.hZ,A.jq,A.pS,A.fh,A.em,A.oT,A.uR,A.er])
q(J.W,[J.it,J.dR,J.ag,J.aM,J.cX,J.dS,J.cm])
q(J.ag,[J.cn,J.w,A.dW,A.fv])
q(J.cn,[J.iS,J.dd,J.aX])
r(J.is,A.fA)
r(J.no,J.w)
q(J.dS,[J.fk,J.iu])
q(A.B,[A.cQ,A.eD,A.fH,A.dn,A.bw,A.b6,A.c8,A.eV,A.eq])
q(A.m,[A.cz,A.x,A.bX,A.c6,A.fb,A.dc,A.c0,A.fU,A.fy,A.hb,A.jB,A.kn,A.eE,A.d0])
q(A.cz,[A.cO,A.hC])
r(A.h5,A.cO)
r(A.h_,A.hC)
q(A.cR,[A.lC,A.lu,A.lB,A.nh,A.p5,A.ug,A.ui,A.qp,A.qo,A.ty,A.tx,A.tb,A.td,A.tc,A.mP,A.mH,A.mL,A.rg,A.rf,A.rr,A.rv,A.ou,A.oB,A.oz,A.oC,A.ox,A.qc,A.r3,A.rQ,A.nx,A.lU,A.mA,A.qD,A.mI,A.uk,A.uB,A.uC,A.or,A.oq,A.lq,A.ls,A.l8,A.le,A.tA,A.lo,A.nD,A.u8,A.lS,A.lT,A.u0,A.uz,A.uy,A.tL,A.lm,A.lk,A.ll,A.lg,A.lz,A.lW,A.p2,A.ur,A.up,A.u3,A.uI,A.pv,A.oI,A.oQ,A.oP,A.oJ,A.oK,A.oL,A.oO,A.oN,A.oG,A.qe,A.qk,A.qj,A.qi,A.qf,A.qg,A.lO,A.lP,A.oX,A.oZ,A.p_,A.p0,A.pr,A.q3,A.q2,A.um,A.un,A.ul,A.mU,A.mT,A.mV,A.mX,A.mZ,A.mW,A.nc,A.on,A.mm,A.t6,A.ux,A.uD,A.uE,A.kY,A.r1,A.r2,A.lF,A.lG,A.lK,A.lL,A.lM,A.mD,A.l5,A.l3,A.rA,A.rD,A.rE,A.nf,A.nd,A.rz,A.og,A.py,A.pz,A.pA,A.pB,A.nT,A.nU,A.nS,A.nR,A.nQ,A.o2,A.nZ,A.o5,A.o6,A.o_,A.pQ,A.mp,A.nF,A.mC,A.oa,A.ob,A.u5,A.lD,A.lE,A.lH,A.lI,A.lJ,A.tH,A.qO,A.qM,A.qS,A.qV,A.qK,A.rZ,A.t_,A.t1,A.om,A.ok,A.ol,A.pp,A.po,A.tV,A.tY,A.pd,A.p7,A.p8,A.p9,A.pe,A.pc,A.pM,A.pP,A.pO,A.pN,A.pL,A.lc,A.la,A.lb,A.qE,A.pl,A.pW,A.pV,A.l_,A.l1,A.rb,A.rc])
q(A.lC,[A.qI,A.lv,A.lQ,A.np,A.uh,A.tz,A.u1,A.mQ,A.mG,A.rh,A.rs,A.rw,A.qm,A.tB,A.rx,A.nt,A.nz,A.mz,A.rN,A.qC,A.pt,A.mK,A.mJ,A.lp,A.lr,A.lt,A.l7,A.nE,A.mx,A.uJ,A.oS,A.qh,A.v5,A.mY,A.rF,A.pR,A.qZ,A.q7,A.pq,A.u_,A.tI])
r(A.ae,A.h_)
q(A.F,[A.cP,A.aZ,A.cb,A.jY])
q(A.V,[A.cZ,A.c3,A.iv,A.jm,A.j0,A.jP,A.dY,A.fn,A.hR,A.a1,A.fO,A.jl,A.aU,A.i6,A.iD])
q(A.y,[A.eb,A.ee,A.cj,A.ea])
r(A.bn,A.eb)
q(A.lB,[A.uw,A.qq,A.qr,A.tf,A.tw,A.qw,A.qx,A.qt,A.qu,A.qv,A.qs,A.mN,A.ri,A.rn,A.rm,A.rk,A.rj,A.rq,A.rp,A.ro,A.rt,A.ru,A.ov,A.oA,A.oy,A.oD,A.ow,A.t5,A.t4,A.ql,A.qH,A.qG,A.rU,A.rS,A.tC,A.tD,A.qb,A.qa,A.tP,A.tp,A.to,A.tM,A.tK,A.os,A.ot,A.op,A.ld,A.tN,A.tO,A.nC,A.nw,A.kT,A.kU,A.us,A.uq,A.ut,A.uu,A.uv,A.uH,A.pw,A.oH,A.oF,A.oR,A.oM,A.tG,A.o7,A.rW,A.p4,A.lN,A.p1,A.oY,A.pZ,A.q_,A.q0,A.q1,A.nb,A.n_,A.n6,A.n7,A.n8,A.n9,A.n4,A.n5,A.n0,A.n1,A.n2,A.n3,A.na,A.ry,A.mn,A.mo,A.mk,A.mj,A.ml,A.mg,A.mf,A.mh,A.mi,A.t7,A.t8,A.uF,A.m1,A.lZ,A.m3,A.m5,A.m7,A.m0,A.m6,A.mb,A.m9,A.m8,A.m2,A.m4,A.ma,A.m_,A.kW,A.kX,A.pE,A.l4,A.rB,A.rC,A.re,A.ne,A.nV,A.o3,A.o4,A.o0,A.o1,A.mq,A.mr,A.nH,A.nG,A.qX,A.r0,A.qY,A.r_,A.qL,A.qR,A.qU,A.qN,A.qT,A.qW,A.qP,A.qQ,A.mu,A.mt,A.ms,A.q5,A.q6,A.t2,A.t0,A.t3,A.tW,A.tX,A.tR,A.tQ,A.tZ,A.tS,A.tT,A.tU,A.pf,A.pa,A.pb,A.p6,A.pK,A.tm,A.tl,A.tk,A.tj,A.pm,A.pn,A.pU,A.l0])
q(A.x,[A.X,A.cV,A.b_,A.bW,A.aF,A.h8])
q(A.X,[A.da,A.a8,A.d7,A.fp,A.jZ])
r(A.bT,A.bX)
r(A.f9,A.dc)
r(A.dM,A.c0)
q(A.hj,[A.k3,A.k4,A.k5,A.k6])
r(A.hk,A.k3)
q(A.k4,[A.N,A.hl,A.hm,A.k7,A.eA,A.k8,A.k9])
q(A.k5,[A.hn,A.ka,A.kb,A.kc])
r(A.kd,A.k6)
r(A.bo,A.f1)
q(A.cu,[A.f2,A.hp])
r(A.f3,A.f2)
r(A.fj,A.nh)
r(A.fz,A.c3)
q(A.p5,[A.oo,A.eW])
q(A.aZ,[A.fm,A.hc])
r(A.bD,A.dW)
q(A.fv,[A.fu,A.dX])
q(A.dX,[A.he,A.hg])
r(A.hf,A.he)
r(A.cq,A.hf)
r(A.hh,A.hg)
r(A.b2,A.hh)
q(A.cq,[A.iF,A.iG])
q(A.b2,[A.iH,A.iI,A.iJ,A.iK,A.fw,A.fx,A.d2])
r(A.ht,A.jP)
r(A.a4,A.eD)
r(A.ao,A.a4)
q(A.av,[A.cA,A.et,A.eB])
r(A.dj,A.cA)
q(A.c9,[A.dt,A.fY])
q(A.dk,[A.a9,A.L])
q(A.cB,[A.bJ,A.cD])
r(A.km,A.fW)
q(A.jO,[A.bu,A.eo])
r(A.hd,A.bJ)
q(A.b6,[A.ce,A.aK])
q(A.je,[A.kl,A.nr])
q(A.cb,[A.dq,A.h1])
r(A.cc,A.hp)
r(A.hy,A.fr)
r(A.de,A.hy)
q(A.jg,[A.hs,A.th,A.rP,A.ds])
r(A.rJ,A.hs)
q(A.i5,[A.cW,A.l6,A.nq])
q(A.cW,[A.hO,A.iz,A.jt])
q(A.af,[A.ks,A.kr,A.hU,A.iy,A.ix,A.jv,A.ju])
q(A.ks,[A.hQ,A.iB])
q(A.kr,[A.hP,A.iA])
q(A.ln,[A.ra,A.rX,A.qz,A.jJ,A.jK,A.k_,A.kv])
r(A.qF,A.qy)
r(A.qn,A.qz)
r(A.iw,A.fn)
r(A.rK,A.i4)
r(A.rL,A.rM)
r(A.rO,A.k_)
r(A.ev,A.rP)
r(A.kx,A.kw)
r(A.tq,A.kx)
q(A.a1,[A.e0,A.fi])
r(A.jN,A.hz)
r(A.d8,A.eF)
r(A.ct,A.bP)
q(A.hV,[A.i_,A.e1])
r(A.cN,A.fH)
r(A.o8,A.hW)
r(A.jA,A.o8)
r(A.hM,A.jA)
q(A.l9,[A.e2,A.cw])
r(A.jf,A.cw)
r(A.eY,A.R)
r(A.nm,A.oU)
q(A.nm,[A.nK,A.pu,A.pY])
q(A.r8,[A.fQ,A.oV,A.dK,A.ad,A.e6,A.nI,A.dO,A.ft,A.ck,A.bt,A.fd,A.cv,A.bQ])
r(A.bc,A.I)
q(A.ca,[A.hi,A.ej,A.h4])
q(A.lw,[A.fo,A.d6])
q(A.md,[A.kZ,A.r5])
r(A.nL,A.kZ)
r(A.il,A.j6)
q(A.e5,[A.es,A.j8])
r(A.e4,A.j9)
r(A.c1,A.j8)
r(A.e8,A.cS)
r(A.hY,A.aB)
q(A.hY,[A.io,A.cl,A.e3])
q(A.hX,[A.jV,A.kk])
r(A.kg,A.lX)
r(A.kh,A.kg)
r(A.bE,A.kh)
r(A.kj,A.ki)
r(A.aT,A.kj)
q(A.aG,[A.di,A.aD])
r(A.ed,A.oj)
q(A.aD,[A.h7,A.h2,A.en,A.eH])
r(A.nP,A.o9)
q(A.nP,[A.jz,A.ek])
r(A.lY,A.i7)
r(A.bm,A.d5)
r(A.jb,A.ja)
r(A.jc,A.jb)
r(A.fC,A.fB)
r(A.jw,A.jc)
r(A.cd,A.jp)
r(A.hT,A.cy)
r(A.jh,A.e4)
r(A.jX,A.ea)
r(A.bd,A.jX)
s(A.eb,A.jn)
s(A.hC,A.y)
s(A.he,A.y)
s(A.hf,A.fe)
s(A.hg,A.y)
s(A.hh,A.fe)
s(A.bJ,A.jF)
s(A.cD,A.kq)
s(A.hy,A.kt)
s(A.kx,A.jg)
s(A.jA,A.kV)
s(A.kg,A.y)
s(A.kh,A.iL)
s(A.ki,A.jo)
s(A.kj,A.F)})()
var v={G:typeof self!="undefined"?self:globalThis,typeUniverse:{eC:new Map(),tR:{},eT:{},tPV:{},sEA:[]},mangledGlobalNames:{c:"int",Y:"double",bO:"num",j:"String",G:"bool",D:"Null",t:"List",k:"Object",a3:"Map",v:"JSObject"},mangledNames:{},types:["~()","D()","~(v)","n<~>()","~(k?)","~(k,aj)","~(c)","D(k,aj)","D(~)","~(~())","D(@)","D(v)","c(aO,c)","~(@)","j(j)","n<bE>()","n<~>(h9)","G(k?)","~(~)","n<~>(n<~>)","v()","n<@>()","G(aP)","j(d1)","G(j)","G(k?,k?)","n<cr?>(n<~>)","c(k?)","c(aO)","~(iX,c,c,c)","c()","c(@,@)","@()","~(j,j)","n<D>()","j(k?)","~(I)","c(aB,c,c,c)","c(aB,c)","n<~>?()","c(aO,c,c,aM)","~(k?,k?)","n<j>(aI)","~(dT)","~([n<~>?])","~(k[aj?])","v(G)","v(k)","@(@)","n<ac<~>>()","~(b5)","G()","n<cy>()","~(du)","~([n<@>?])","~(iX,c)","G(ca)","j(Z)","dL(k?)","K<j,+atLast,priority,sinceLast,targetCount(c,c,c,c)>(j,k?)","j(+(j,k?))","n<~>(ac<~>)","n<+immediateRestart(G)>()","@(@,j)","n<j>()","n<j>(n<~>)","c(c)","n<e2>(n<~>)","n<dQ?>()","n<dQ?>(aI)","a3<j,@>(+name,parameters(j,j))","n<+immediateRestart(G)>(n<~>)","n<~>(aI)","B<aR>?(cw)","D(cr?)","e9()","n<+(k,D)>(ad,k,n<~>)","e1()","0&(j,c?)","v?()","~(aJ)","~(j)","+name,parameters(j,j)(k?)","n<~>(v)","n<+(D,D)>()","n<+(v,D)>()","n<+(bD?,w<k?>?)>()","+(k?,w<k?>?)/()","D(@,aj)","j?()","c(bv)","D(aX,aX)","k(bv)","k(aP)","c(aP,aP)","t<bv>(K<k,t<aP>>)","k?(~)","c1()","k(k,aj)","~(c,j,c)","k?(k?)","~(c7,dh,c7,~())","~(aM,c)","aO?(aB,c,c,c,c)","c(aB,c,c)","~(c,@)","c(aB?,c,c)","~(@,aj)","l<@>?()","G(j,j)","c(aO,aM)","c(j)","c(aO,c,c)","em()","~(~(c,j,c),c,c,c,aM)","D(j,j[k?])","~(bY<t<c>>)","c(iX,c,c,c,c)","c(c(c),c)","c(v7,c)","c(v7,c,c)","~(t<c>)","v(w<k?>)","fs()","v(v?)","~(cM)","n<~>(c,be)","n<~>(c)","be()","n<v>(j)","D(bU)","n<D>(v)","~(@,@)","D(~())","D(k?,aj)","j?(k?)","dU()","j?(j?)","~(cS)","v(v)","n<0^>(0^())<k?>","n<v>()","@(j)","c(c())","n<ac<b5>>()","j(j?)","bc(I)","G(el)","G(bc)","n<cT>()","0&(k?,aj)","n<bE>(aA)","n<aT?>(aA)","I(I,I)","B<I>(B<I>)","G(I)","dl<@,@>(ah<@>)","~(bY<br<j>>)","n<c?>(aA)","0&(bm,aj)","n<G>(aI)","I?(v)","G(I?)","n<k?>(k?)","Z(Z,j)","ev(ah<j>)","0^(0^,0^)<bO>","ar(a3<j,k?>)","ei(ah<be>)","cs(k)","I(br<j>)","c(c,c)"],interceptorsByTag:null,leafTags:null,arrayRti:Symbol("$ti"),rttc:{"1;immediateRestart":a=>b=>b instanceof A.hk&&a.b(b.a),"2;":(a,b)=>c=>c instanceof A.N&&a.b(c.a)&&b.b(c.b),"2;basicSupport,supportsReadWriteUnsafe":(a,b)=>c=>c instanceof A.hl&&a.b(c.a)&&b.b(c.b),"2;controller,sync":(a,b)=>c=>c instanceof A.hm&&a.b(c.a)&&b.b(c.b),"2;downloaded,total":(a,b)=>c=>c instanceof A.k7&&a.b(c.a)&&b.b(c.b),"2;file,outFlags":(a,b)=>c=>c instanceof A.eA&&a.b(c.a)&&b.b(c.b),"2;name,parameters":(a,b)=>c=>c instanceof A.k8&&a.b(c.a)&&b.b(c.b),"2;result,resultCode":(a,b)=>c=>c instanceof A.k9&&a.b(c.a)&&b.b(c.b),"3;":(a,b,c)=>d=>d instanceof A.hn&&a.b(d.a)&&b.b(d.b)&&c.b(d.c),"3;autocommit,lastInsertRowid,result":(a,b,c)=>d=>d instanceof A.ka&&a.b(d.a)&&b.b(d.b)&&c.b(d.c),"3;connectName,connectPort,lockName":(a,b,c)=>d=>d instanceof A.kb&&a.b(d.a)&&b.b(d.b)&&c.b(d.c),"3;hasSynced,lastSyncedAt,priority":(a,b,c)=>d=>d instanceof A.kc&&a.b(d.a)&&b.b(d.b)&&c.b(d.c),"4;atLast,priority,sinceLast,targetCount":a=>b=>b instanceof A.kd&&A.DY(a,b.a)}}
A.BY(v.typeUniverse,JSON.parse('{"aX":"cn","iS":"cn","dd":"cn","Et":"dW","aM":{"W":[]},"w":{"t":["1"],"ag":[],"x":["1"],"W":[],"v":[],"m":["1"],"aE":["1"]},"it":{"W":[],"G":[],"a_":[]},"dR":{"W":[],"D":[],"a_":[]},"ag":{"W":[],"v":[]},"cn":{"ag":[],"W":[],"v":[]},"cX":{"W":[]},"is":{"fA":[]},"no":{"w":["1"],"t":["1"],"ag":[],"x":["1"],"W":[],"v":[],"m":["1"],"aE":["1"]},"dS":{"Y":[],"W":[],"a7":["bO"]},"fk":{"Y":[],"c":[],"W":[],"a7":["bO"],"a_":[]},"iu":{"Y":[],"W":[],"a7":["bO"],"a_":[]},"cm":{"j":[],"W":[],"a7":["j"],"aE":["@"],"a_":[]},"cQ":{"B":["2"],"B.T":"2"},"dG":{"ac":["2"]},"cz":{"m":["2"]},"cO":{"cz":["1","2"],"m":["2"],"m.E":"2"},"h5":{"cO":["1","2"],"cz":["1","2"],"x":["2"],"m":["2"],"m.E":"2"},"h_":{"y":["2"],"t":["2"],"cz":["1","2"],"x":["2"],"m":["2"]},"ae":{"h_":["1","2"],"y":["2"],"t":["2"],"cz":["1","2"],"x":["2"],"m":["2"],"y.E":"2","m.E":"2"},"cP":{"F":["3","4"],"a3":["3","4"],"F.V":"4","F.K":"3"},"cZ":{"V":[]},"bn":{"y":["c"],"t":["c"],"x":["c"],"m":["c"],"y.E":"c"},"x":{"m":["1"]},"X":{"x":["1"],"m":["1"]},"da":{"X":["1"],"x":["1"],"m":["1"],"X.E":"1","m.E":"1"},"bX":{"m":["2"],"m.E":"2"},"bT":{"bX":["1","2"],"x":["2"],"m":["2"],"m.E":"2"},"a8":{"X":["2"],"x":["2"],"m":["2"],"X.E":"2","m.E":"2"},"c6":{"m":["1"],"m.E":"1"},"fb":{"m":["2"],"m.E":"2"},"dc":{"m":["1"],"m.E":"1"},"f9":{"dc":["1"],"x":["1"],"m":["1"],"m.E":"1"},"c0":{"m":["1"],"m.E":"1"},"dM":{"c0":["1"],"x":["1"],"m":["1"],"m.E":"1"},"cV":{"x":["1"],"m":["1"],"m.E":"1"},"fU":{"m":["1"],"m.E":"1"},"fy":{"m":["1"],"m.E":"1"},"eb":{"y":["1"],"t":["1"],"x":["1"],"m":["1"]},"d7":{"X":["1"],"x":["1"],"m":["1"],"X.E":"1","m.E":"1"},"f1":{"a3":["1","2"]},"bo":{"f1":["1","2"],"a3":["1","2"]},"hb":{"m":["1"],"m.E":"1"},"f2":{"cu":["1"],"br":["1"],"x":["1"],"m":["1"]},"f3":{"cu":["1"],"br":["1"],"x":["1"],"m":["1"]},"fz":{"c3":[],"V":[]},"iv":{"V":[]},"jm":{"V":[]},"iO":{"J":[]},"hq":{"aj":[]},"j0":{"V":[]},"aZ":{"F":["1","2"],"a3":["1","2"],"F.V":"2","F.K":"1"},"b_":{"x":["1"],"m":["1"],"m.E":"1"},"bW":{"x":["1"],"m":["1"],"m.E":"1"},"aF":{"x":["K<1,2>"],"m":["K<1,2>"],"m.E":"K<1,2>"},"fm":{"aZ":["1","2"],"F":["1","2"],"a3":["1","2"],"F.V":"2","F.K":"1"},"ey":{"iW":[],"d1":[]},"jB":{"m":["iW"],"m.E":"iW"},"fI":{"d1":[]},"kn":{"m":["d1"],"m.E":"d1"},"bD":{"ag":[],"W":[],"v":[],"cM":[],"a_":[]},"dW":{"ag":[],"W":[],"v":[],"cM":[],"a_":[]},"fv":{"ag":[],"W":[],"v":[]},"ku":{"cM":[]},"fu":{"ag":[],"uO":[],"W":[],"v":[],"a_":[]},"dX":{"aY":["1"],"ag":[],"W":[],"v":[],"aE":["1"]},"cq":{"y":["Y"],"t":["Y"],"aY":["Y"],"ag":[],"x":["Y"],"W":[],"v":[],"aE":["Y"],"m":["Y"]},"b2":{"y":["c"],"t":["c"],"aY":["c"],"ag":[],"x":["c"],"W":[],"v":[],"aE":["c"],"m":["c"]},"iF":{"cq":[],"mE":[],"y":["Y"],"t":["Y"],"aY":["Y"],"ag":[],"x":["Y"],"W":[],"v":[],"aE":["Y"],"m":["Y"],"a_":[],"y.E":"Y"},"iG":{"cq":[],"mF":[],"y":["Y"],"t":["Y"],"aY":["Y"],"ag":[],"x":["Y"],"W":[],"v":[],"aE":["Y"],"m":["Y"],"a_":[],"y.E":"Y"},"iH":{"b2":[],"ni":[],"y":["c"],"t":["c"],"aY":["c"],"ag":[],"x":["c"],"W":[],"v":[],"aE":["c"],"m":["c"],"a_":[],"y.E":"c"},"iI":{"b2":[],"nj":[],"y":["c"],"t":["c"],"aY":["c"],"ag":[],"x":["c"],"W":[],"v":[],"aE":["c"],"m":["c"],"a_":[],"y.E":"c"},"iJ":{"b2":[],"nk":[],"y":["c"],"t":["c"],"aY":["c"],"ag":[],"x":["c"],"W":[],"v":[],"aE":["c"],"m":["c"],"a_":[],"y.E":"c"},"iK":{"b2":[],"pi":[],"y":["c"],"t":["c"],"aY":["c"],"ag":[],"x":["c"],"W":[],"v":[],"aE":["c"],"m":["c"],"a_":[],"y.E":"c"},"fw":{"b2":[],"pj":[],"y":["c"],"t":["c"],"aY":["c"],"ag":[],"x":["c"],"W":[],"v":[],"aE":["c"],"m":["c"],"a_":[],"y.E":"c"},"fx":{"b2":[],"pk":[],"y":["c"],"t":["c"],"aY":["c"],"ag":[],"x":["c"],"W":[],"v":[],"aE":["c"],"m":["c"],"a_":[],"y.E":"c"},"d2":{"b2":[],"be":[],"y":["c"],"t":["c"],"aY":["c"],"ag":[],"x":["c"],"W":[],"v":[],"aE":["c"],"m":["c"],"a_":[],"y.E":"c"},"jP":{"V":[]},"ht":{"c3":[],"V":[]},"a2":{"V":[]},"l":{"n":["1"]},"bY":{"bF":["1"],"ah":["1"]},"bF":{"ah":["1"]},"av":{"ac":["1"],"av.T":"1"},"fX":{"cU":["1"]},"eE":{"m":["1"],"m.E":"1"},"ao":{"a4":["1"],"eD":["1"],"B":["1"],"B.T":"1"},"dj":{"cA":["1"],"av":["1"],"ac":["1"],"av.T":"1"},"c9":{"bF":["1"],"ah":["1"]},"dt":{"c9":["1"],"bF":["1"],"ah":["1"]},"fY":{"c9":["1"],"bF":["1"],"ah":["1"]},"jj":{"J":[]},"dY":{"V":[]},"dk":{"cU":["1"]},"a9":{"dk":["1"],"cU":["1"]},"L":{"dk":["1"],"cU":["1"]},"fH":{"B":["1"]},"cB":{"bF":["1"],"ah":["1"]},"bJ":{"cB":["1"],"bF":["1"],"ah":["1"]},"cD":{"cB":["1"],"bF":["1"],"ah":["1"]},"a4":{"eD":["1"],"B":["1"],"B.T":"1"},"cA":{"av":["1"],"ac":["1"],"av.T":"1"},"eD":{"B":["1"]},"ep":{"ac":["1"]},"dn":{"B":["1"],"B.T":"1"},"bw":{"B":["1"],"B.T":"1"},"hd":{"bJ":["1"],"cB":["1"],"bY":["1"],"bF":["1"],"ah":["1"]},"b6":{"B":["2"]},"et":{"av":["2"],"ac":["2"],"av.T":"2"},"ce":{"b6":["1","1"],"B":["1"],"B.T":"1","b6.T":"1","b6.S":"1"},"aK":{"b6":["1","2"],"B":["2"],"B.T":"2","b6.T":"2","b6.S":"1"},"h6":{"ah":["1"]},"eB":{"av":["2"],"ac":["2"],"av.T":"2"},"c8":{"B":["2"],"B.T":"2"},"cb":{"F":["1","2"],"a3":["1","2"],"F.V":"2","F.K":"1"},"dq":{"cb":["1","2"],"F":["1","2"],"a3":["1","2"],"F.V":"2","F.K":"1"},"h1":{"cb":["1","2"],"F":["1","2"],"a3":["1","2"],"F.V":"2","F.K":"1"},"h8":{"x":["1"],"m":["1"],"m.E":"1"},"hc":{"aZ":["1","2"],"F":["1","2"],"a3":["1","2"],"F.V":"2","F.K":"1"},"cc":{"cu":["1"],"br":["1"],"x":["1"],"m":["1"]},"d0":{"m":["1"],"m.E":"1"},"y":{"t":["1"],"x":["1"],"m":["1"]},"F":{"a3":["1","2"]},"fr":{"a3":["1","2"]},"de":{"fr":["1","2"],"kt":["1","2"],"a3":["1","2"]},"fp":{"X":["1"],"x":["1"],"m":["1"],"X.E":"1","m.E":"1"},"cu":{"br":["1"],"x":["1"],"m":["1"]},"hp":{"cu":["1"],"br":["1"],"x":["1"],"m":["1"]},"dl":{"ah":["1"]},"ev":{"ah":["j"]},"jY":{"F":["j","@"],"a3":["j","@"],"F.V":"@","F.K":"j"},"jZ":{"X":["j"],"x":["j"],"m":["j"],"X.E":"j","m.E":"j"},"hO":{"cW":[]},"ks":{"af":["j","t<c>"]},"hQ":{"af":["j","t<c>"],"af.T":"t<c>"},"kr":{"af":["t<c>","j"]},"hP":{"af":["t<c>","j"],"af.T":"j"},"hU":{"af":["t<c>","j"],"af.T":"j"},"fn":{"V":[]},"iw":{"V":[]},"iy":{"af":["k?","j"],"af.T":"j"},"ix":{"af":["j","k?"],"af.T":"k?"},"iz":{"cW":[]},"iB":{"af":["j","t<c>"],"af.T":"t<c>"},"iA":{"af":["t<c>","j"],"af.T":"j"},"jt":{"cW":[]},"jv":{"af":["j","t<c>"],"af.T":"t<c>"},"ju":{"af":["t<c>","j"],"af.T":"j"},"w7":{"a7":["w7"]},"bR":{"a7":["bR"]},"Y":{"a7":["bO"]},"bS":{"a7":["bS"]},"c":{"a7":["bO"]},"t":{"x":["1"],"m":["1"]},"bO":{"a7":["bO"]},"iW":{"d1":[]},"br":{"x":["1"],"m":["1"]},"j":{"a7":["j"]},"az":{"a7":["w7"]},"hR":{"V":[]},"c3":{"V":[]},"a1":{"V":[]},"e0":{"V":[]},"fi":{"V":[]},"fO":{"V":[]},"jl":{"V":[]},"aU":{"V":[]},"i6":{"V":[]},"iP":{"V":[]},"fF":{"V":[]},"jQ":{"J":[]},"aS":{"J":[]},"ir":{"J":[],"V":[]},"ko":{"aj":[]},"hz":{"jr":[]},"bh":{"jr":[]},"jN":{"jr":[]},"iN":{"J":[]},"R":{"a3":["2","3"]},"d8":{"eF":["1","br<1>"],"eF.E":"1"},"ct":{"J":[]},"hV":{"lA":[]},"i_":{"lA":[]},"cN":{"B":["t<c>"],"B.T":"t<c>"},"bP":{"J":[]},"jf":{"cw":[]},"eY":{"R":["j","j","1"],"a3":["j","1"],"R.K":"j","R.V":"1","R.C":"j"},"co":{"a7":["co"]},"iR":{"J":[]},"db":{"J":[]},"f4":{"J":[]},"dZ":{"J":[]},"cY":{"dQ":[]},"bc":{"I":[]},"dH":{"J":[]},"hi":{"ca":[]},"ej":{"ca":[]},"h4":{"ca":[]},"fq":{"b4":[],"ar":[]},"dN":{"ar":[]},"fP":{"b4":[],"ar":[]},"fc":{"b4":[],"ar":[]},"dI":{"ar":[]},"f8":{"b4":[],"ar":[]},"f_":{"b4":[],"ar":[]},"fg":{"b4":[],"ar":[]},"fN":{"b4":[],"ar":[]},"ei":{"ah":["t<c>"]},"cs":{"aR":[]},"dK":{"aR":[]},"fR":{"aR":[]},"fM":{"aR":[]},"ff":{"aR":[]},"f0":{"aR":[]},"e1":{"lA":[]},"fV":{"bM":[]},"ho":{"bM":[]},"h3":{"bM":[]},"h0":{"bM":[]},"i3":{"J":[]},"il":{"bs":[],"a7":["bs"]},"es":{"c1":[],"a7":["j7"]},"bs":{"a7":["bs"]},"j6":{"bs":[],"a7":["bs"]},"j7":{"a7":["j7"]},"j8":{"a7":["j7"]},"j9":{"J":[]},"e4":{"aS":[],"J":[]},"e5":{"a7":["j7"]},"c1":{"a7":["j7"]},"d9":{"J":[]},"e8":{"cS":[]},"io":{"aB":[]},"jV":{"fT":[],"aO":[]},"bE":{"y":["aT"],"t":["aT"],"x":["aT"],"m":["aT"],"y.E":"aT"},"aT":{"jo":["j","@"],"F":["j","@"],"a3":["j","@"],"F.V":"@","F.K":"j"},"c5":{"J":[]},"hY":{"aB":[]},"hX":{"fT":[],"aO":[]},"di":{"aG":["di"],"aG.E":"di"},"ee":{"y":["cx"],"t":["cx"],"x":["cx"],"m":["cx"],"y.E":"cx"},"eV":{"B":["1"],"B.T":"1"},"cl":{"aB":[]},"aD":{"aG":["aD"]},"jW":{"fT":[],"aO":[]},"h7":{"aD":[],"aG":["aD"],"aG.E":"aD"},"h2":{"aD":[],"aG":["aD"],"aG.E":"aD"},"en":{"aD":[],"aG":["aD"],"aG.E":"aD"},"eH":{"aD":[],"aG":["aD"],"aG.E":"aD"},"e3":{"aB":[]},"kk":{"fT":[],"aO":[]},"eZ":{"J":[]},"iY":{"wf":[]},"cj":{"y":["k?"],"t":["k?"],"x":["k?"],"m":["k?"],"y.E":"k?"},"bm":{"J":[]},"d5":{"J":[]},"ek":{"wc":[]},"iD":{"V":[]},"jb":{"aI":[],"aA":[]},"jc":{"aI":[],"aA":[]},"bA":{"J":[]},"jp":{"aA":[]},"fB":{"aA":[]},"fC":{"aI":[],"aA":[]},"aI":{"aA":[]},"ja":{"aI":[],"aA":[]},"cd":{"aA":[]},"jw":{"vd":[],"aI":[],"aA":[]},"hT":{"cy":[]},"jh":{"aS":[],"J":[]},"bd":{"ea":["c"],"y":["c"],"t":["c"],"x":["c"],"m":["c"],"y.E":"c"},"ea":{"y":["1"],"t":["1"],"x":["1"],"m":["1"]},"jX":{"ea":["c"],"y":["c"],"t":["c"],"x":["c"],"m":["c"]},"eq":{"B":["1"],"B.T":"1"},"er":{"ac":["1"]},"nk":{"t":["c"],"x":["c"],"m":["c"]},"be":{"t":["c"],"x":["c"],"m":["c"]},"pk":{"t":["c"],"x":["c"],"m":["c"]},"ni":{"t":["c"],"x":["c"],"m":["c"]},"pi":{"t":["c"],"x":["c"],"m":["c"]},"nj":{"t":["c"],"x":["c"],"m":["c"]},"pj":{"t":["c"],"x":["c"],"m":["c"]},"mE":{"t":["Y"],"x":["Y"],"m":["Y"]},"mF":{"t":["Y"],"x":["Y"],"m":["Y"]},"vd":{"aI":[],"aA":[]}}'))
A.BX(v.typeUniverse,JSON.parse('{"eg":1,"j3":1,"ic":1,"iM":1,"fe":1,"jn":1,"eb":1,"hC":2,"f2":1,"d_":1,"b0":1,"dX":1,"ah":1,"kp":1,"dY":2,"fH":1,"je":2,"kq":1,"jF":1,"fW":1,"km":1,"jO":1,"bu":1,"ez":1,"bN":1,"h6":1,"kl":2,"hp":1,"hy":2,"dl":2,"i4":1,"i5":2,"hs":1,"ii":1,"fS":1,"f7":1,"iL":1,"ft":1,"zs":1}'))
var u={S:"\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\u03f6\x00\u0404\u03f4 \u03f4\u03f6\u01f6\u01f6\u03f6\u03fc\u01f4\u03ff\u03ff\u0584\u03ff\u03ff\u03ff\u03ff\u03ff\u03ff\u03ff\u03ff\u03ff\u03ff\u05d4\u01f4\x00\u01f4\x00\u0504\u05c4\u03ff\u03ff\u03ff\u03ff\u03ff\u03ff\u03ff\u03ff\u03ff\u03ff\u03ff\u03ff\u03ff\u03ff\u03ff\u03ff\u03ff\u03ff\u03ff\u03ff\u03ff\u03ff\u03ff\u03ff\u03ff\u03ff\u0400\x00\u0400\u0200\u03f7\u0200\u03ff\u03ff\u03ff\u03ff\u03ff\u03ff\u03ff\u03ff\u03ff\u03ff\u03ff\u03ff\u03ff\u03ff\u03ff\u03ff\u03ff\u03ff\u03ff\u03ff\u03ff\u03ff\u03ff\u03ff\u03ff\u03ff\u0200\u0200\u0200\u03f7\x00",D:" must not be greater than the number of characters in the file, ",U:"ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/",l:"Applying checkpoint is blocked on local mutations, but no uploader is set. The sync client cannot proceed.",t:"Broadcast stream controllers do not support pause callbacks",O:"Cannot change the length of a fixed-length list",A:"Cannot extract a file path from a URI with a fragment component",z:"Cannot extract a file path from a URI with a query component",Q:"Cannot extract a non-Windows file path from a file URI with an authority",c:"Cannot fire new event. Controller is already firing an event",w:"Error handler must accept one Object or one Object and a StackTrace as arguments, and return a value of the returned future's type",B:"SELECT seq FROM main.sqlite_sequence WHERE name = 'ps_crud'",f:"Tried to operate on a released prepared statement",y:"handleError callback must take either an Object (the error), or both an Object (the error) and a StackTrace.",E:"max must be in range 0 < max \u2264 2^32, was "}
var t=(function rtii(){var s=A.ap
return{fM:s("@<@>"),fN:s("bm"),ie:s("zs<k?>"),om:s("eV<w<k?>>"),lo:s("cM"),fW:s("uO"),kj:s("eY<j>"),eg:s("wc"),dF:s("lA()"),V:s("bn"),fw:s("cS"),bP:s("a7<@>"),p6:s("cT"),br:s("cU<v>"),kn:s("cU<k?>"),A:s("cU<~>"),hM:s("ci"),em:s("dL"),kS:s("wf"),lp:s("ia"),O:s("x<@>"),C:s("V"),L:s("J"),eZ:s("ij"),pk:s("mE"),kI:s("mF"),lW:s("aS"),gY:s("Eo"),nW:s("n<v>"),mj:s("n<D>"),nK:s("n<+(k?,w<k?>?)>"),fP:s("n<bU?>"),cI:s("n<j?>"),jN:s("n<ed?>"),p8:s("n<~>"),cF:s("cl"),m6:s("ni"),bW:s("nj"),g2:s("dQ"),jx:s("nk"),mT:s("W"),ks:s("m<ar>"),e7:s("m<@>"),en:s("w<n<@>>"),M:s("w<n<~>>"),kG:s("w<v>"),dO:s("w<t<k?>>"),hf:s("w<k>"),fU:s("w<+controller,sync(bY<b5>,G)>"),lw:s("w<+controller,sync(bY<~>,G)>"),kC:s("w<+(cv,j)>"),iE:s("w<+(j,k?)>"),bN:s("w<+name,parameters(j,j)>"),cH:s("w<+hasSynced,lastSyncedAt,priority(G?,bR?,c)>"),lE:s("w<e8>"),a6:s("w<ac<I>>"),bO:s("w<ac<~>>"),fu:s("w<B<aR>>"),i3:s("w<B<~>>"),s:s("w<j>"),az:s("w<ek>"),ba:s("w<el>"),dB:s("w<bL<@>>"),g7:s("w<aP>"),dg:s("w<bv>"),o6:s("w<k2>"),jI:s("w<du>"),gk:s("w<Y>"),dG:s("w<@>"),t:s("w<c>"),b9:s("w<a2?>"),c:s("w<k?>"),mf:s("w<j?>"),iy:s("aE<@>"),v:s("dR"),m:s("v"),bJ:s("aM"),g:s("aX"),dX:s("aY<@>"),d9:s("ag"),kk:s("d0<di>"),p3:s("d0<aD>"),mu:s("t<w<k?>>"),ip:s("t<v>"),eL:s("t<+name,parameters(j,j)>"),k:s("t<j>"),j:s("t<@>"),f4:s("t<c>"),ia:s("t<k?>"),fi:s("t<j?>"),ag:s("dT"),W:s("dU"),gc:s("K<j,j>"),lx:s("K<j,+atLast,priority,sinceLast,targetCount(c,c,c,c)>"),ea:s("a3<j,@>"),dV:s("a3<j,c>"),av:s("a3<@,@>"),f:s("a3<j,k?>"),iZ:s("a8<j,@>"),eK:s("a8<+(j,k?),j>"),jC:s("Es"),a:s("bD"),dQ:s("cq"),aj:s("b2"),Z:s("d2"),Y:s("b4"),bC:s("fy<n<~>>"),P:s("D"),K:s("k"),lZ:s("Ev"),aK:s("+()"),U:s("+immediateRestart(G)"),ja:s("+(v,dJ)"),iS:s("+(v,D)"),lg:s("+(D,D)"),k0:s("+(k,D)"),cU:s("+(cv,j)"),E:s("+name,parameters(j,j)"),l4:s("+(ad,k)"),mk:s("+(G,v)"),kO:s("+basicSupport,supportsReadWriteUnsafe(G,G)"),mt:s("+(v?,v)"),jc:s("+(bD?,w<k?>?)"),iu:s("+(k?,w<k?>?)"),ii:s("+autocommit,lastInsertRowid,result(G,c,bE)"),cV:s("+atLast,priority,sinceLast,targetCount(c,c,c,c)"),lu:s("iW"),b:s("e2"),G:s("bE"),hF:s("d7<j>"),oy:s("aT"),g_:s("e3"),hq:s("bs"),ol:s("c1"),e1:s("b5"),l:s("aj"),ao:s("bF<I>"),a9:s("fG<bM>"),ha:s("ac<b5>"),ey:s("ac<~>"),ir:s("B<bM>"),n:s("cw"),N:s("j"),of:s("Z"),o:s("aR"),jM:s("db"),mO:s("e9"),k4:s("aJ"),aJ:s("a_"),do:s("c3"),i7:s("pi"),mC:s("pj"),oR:s("bd"),nn:s("pk"),p:s("be"),cx:s("dd"),ph:s("de<j,j>"),d:s("I"),R:s("jr"),e6:s("aB"),j2:s("fT"),w:s("ed"),m1:s("vd"),lS:s("fU<j>"),u:s("cy"),iq:s("a9<be>"),ho:s("a9<c>"),if:s("a9<ci?>"),mE:s("a9<k?>"),h:s("a9<~>"),it:s("c8<@,j>"),jB:s("c8<@,be>"),hi:s("ca"),fK:s("em"),Q:s("dm<v>"),hV:s("dn<I>"),d4:s("eq<v>"),nI:s("l<fh>"),fV:s("l<bU>"),a7:s("l<v>"),e:s("l<0&>"),jz:s("l<be>"),B:s("l<G>"),_:s("l<@>"),hy:s("l<c>"),iB:s("l<ci?>"),ny:s("l<k?>"),D:s("l<~>"),nf:s("aP"),mp:s("dq<k?,k?>"),fA:s("ex"),fb:s("bw<t<c>>"),cn:s("bw<br<j>>"),pp:s("bM"),jy:s("cC<b5,~()>"),af:s("cC<~,G()>"),lU:s("cC<~,~()>"),aP:s("L<fh>"),l6:s("L<bU>"),h1:s("L<v>"),ex:s("L<G>"),gW:s("L<k?>"),F:s("L<~>"),y:s("G"),i:s("Y"),z:s("@"),mq:s("@(k)"),ng:s("@(k,aj)"),S:s("c"),gO:s("ci?"),d_:s("f5?"),gK:s("n<D>?"),m2:s("n<~>?"),b3:s("bU?"),fo:s("dQ?"),mU:s("v?"),h9:s("a3<j,k?>?"),aC:s("bD?"),X:s("k?"),J:s("cr?"),x:s("aT?"),mQ:s("ac<bM>?"),T:s("j?"),a_:s("bd?"),he:s("ed?"),dd:s("aP?"),o9:s("G?"),jX:s("Y?"),I:s("c?"),jh:s("bO?"),q:s("bO"),H:s("~"),cj:s("~()"),i6:s("~(k)"),r:s("~(k,aj)")}})();(function constants(){var s=hunkHelpers.makeConstList
B.bi=J.W.prototype
B.c=J.w.prototype
B.b=J.fk.prototype
B.aa=J.dR.prototype
B.ab=J.dS.prototype
B.a=J.cm.prototype
B.bj=J.aX.prototype
B.bk=J.ag.prototype
B.af=A.fu.prototype
B.M=A.fw.prototype
B.e=A.d2.prototype
B.ag=J.iS.prototype
B.a_=J.dd.prototype
B.B=new A.bm("Operation was cancelled",null)
B.a0=new A.hP(!1,127)
B.aJ=new A.hQ(127)
B.b2=new A.dn(A.ap("dn<t<c>>"))
B.aK=new A.cN(B.b2)
B.aL=new A.fj(A.DX(),A.ap("fj<c>"))
B.bY=new A.hU()
B.aM=new A.l6()
B.aN=new A.i3()
B.aO=new A.f_()
B.C=new A.f7()
B.aP=new A.f8()
B.a1=new A.ic()
B.aQ=new A.ir()
B.a2=function getTagFallback(o) {
  var s = Object.prototype.toString.call(o);
  return s.substring(8, s.length - 1);
}
B.aR=function() {
  var toStringFunction = Object.prototype.toString;
  function getTag(o) {
    var s = toStringFunction.call(o);
    return s.substring(8, s.length - 1);
  }
  function getUnknownTag(object, tag) {
    if (/^HTML[A-Z].*Element$/.test(tag)) {
      var name = toStringFunction.call(object);
      if (name == "[object Object]") return null;
      return "HTMLElement";
    }
  }
  function getUnknownTagGenericBrowser(object, tag) {
    if (object instanceof HTMLElement) return "HTMLElement";
    return getUnknownTag(object, tag);
  }
  function prototypeForTag(tag) {
    if (typeof window == "undefined") return null;
    if (typeof window[tag] == "undefined") return null;
    var constructor = window[tag];
    if (typeof constructor != "function") return null;
    return constructor.prototype;
  }
  function discriminator(tag) { return null; }
  var isBrowser = typeof HTMLElement == "function";
  return {
    getTag: getTag,
    getUnknownTag: isBrowser ? getUnknownTagGenericBrowser : getUnknownTag,
    prototypeForTag: prototypeForTag,
    discriminator: discriminator };
}
B.aW=function(getTagFallback) {
  return function(hooks) {
    if (typeof navigator != "object") return hooks;
    var userAgent = navigator.userAgent;
    if (typeof userAgent != "string") return hooks;
    if (userAgent.indexOf("DumpRenderTree") >= 0) return hooks;
    if (userAgent.indexOf("Chrome") >= 0) {
      function confirm(p) {
        return typeof window == "object" && window[p] && window[p].name == p;
      }
      if (confirm("Window") && confirm("HTMLElement")) return hooks;
    }
    hooks.getTag = getTagFallback;
  };
}
B.aS=function(hooks) {
  if (typeof dartExperimentalFixupGetTag != "function") return hooks;
  hooks.getTag = dartExperimentalFixupGetTag(hooks.getTag);
}
B.aV=function(hooks) {
  if (typeof navigator != "object") return hooks;
  var userAgent = navigator.userAgent;
  if (typeof userAgent != "string") return hooks;
  if (userAgent.indexOf("Firefox") == -1) return hooks;
  var getTag = hooks.getTag;
  var quickMap = {
    "BeforeUnloadEvent": "Event",
    "DataTransfer": "Clipboard",
    "GeoGeolocation": "Geolocation",
    "Location": "!Location",
    "WorkerMessageEvent": "MessageEvent",
    "XMLDocument": "!Document"};
  function getTagFirefox(o) {
    var tag = getTag(o);
    return quickMap[tag] || tag;
  }
  hooks.getTag = getTagFirefox;
}
B.aU=function(hooks) {
  if (typeof navigator != "object") return hooks;
  var userAgent = navigator.userAgent;
  if (typeof userAgent != "string") return hooks;
  if (userAgent.indexOf("Trident/") == -1) return hooks;
  var getTag = hooks.getTag;
  var quickMap = {
    "BeforeUnloadEvent": "Event",
    "DataTransfer": "Clipboard",
    "HTMLDDElement": "HTMLElement",
    "HTMLDTElement": "HTMLElement",
    "HTMLPhraseElement": "HTMLElement",
    "Position": "Geoposition"
  };
  function getTagIE(o) {
    var tag = getTag(o);
    var newTag = quickMap[tag];
    if (newTag) return newTag;
    if (tag == "Object") {
      if (window.DataView && (o instanceof window.DataView)) return "DataView";
    }
    return tag;
  }
  function prototypeForTagIE(tag) {
    var constructor = window[tag];
    if (constructor == null) return null;
    return constructor.prototype;
  }
  hooks.getTag = getTagIE;
  hooks.prototypeForTag = prototypeForTagIE;
}
B.aT=function(hooks) {
  var getTag = hooks.getTag;
  var prototypeForTag = hooks.prototypeForTag;
  function getTagFixed(o) {
    var tag = getTag(o);
    if (tag == "Document") {
      if (!!o.xmlVersion) return "!Document";
      return "!HTMLDocument";
    }
    return tag;
  }
  function prototypeForTagFixed(tag) {
    if (tag == "Document") return null;
    return prototypeForTag(tag);
  }
  hooks.getTag = getTagFixed;
  hooks.prototypeForTag = prototypeForTagFixed;
}
B.a3=function(hooks) { return hooks; }

B.h=new A.nq()
B.k=new A.iz()
B.r=new A.fo()
B.aX=new A.nr()
B.x=new A.iE(A.ap("iE<j,@>"))
B.aY=new A.iP()
B.d=new A.od()
B.b_=new A.d8(A.ap("d8<j>"))
B.aZ=new A.d8(A.ap("d8<+name,parameters(j,j)>"))
B.b0=new A.fM()
B.a4=new A.fR()
B.l=new A.jt()
B.o=new A.jv()
B.b1=new A.r5()
B.y=new A.r7()
B.a5=new A.h4()
B.b3=new A.rG()
B.D=new A.hi()
B.t=new A.ko()
B.b4=new A.ts()
B.b5=new A.dH("The PowerSync service does not support checkpoint requests. Update to PowerSync service version 1.24.0 or later to use this API.")
B.z=new A.dH("Cannot request checkpoints, sync client is disconnected")
B.b6=new A.dH("Connected with legacy checkpoint mode, cannot request checkpoints")
B.b7=new A.dK(0,"established")
B.b8=new A.dK(1,"end")
B.E=new A.bQ(3,"updateSubscriptionManagement")
B.F=new A.bQ(4,"notifyUpdates")
B.a6=new A.bS(0)
B.G=new A.bS(1e4)
B.u=new A.bS(5e6)
B.H=new A.ck("x",1,"opfsExternalLocks")
B.a7=new A.ck("y",2,"opfsExternalLocksWorkaround")
B.a8=new A.dO("/database",0,"database")
B.a9=new A.dO("/database-journal",1,"journal")
B.bl=new A.ix(null)
B.bm=new A.iy(null)
B.ac=new A.iA(!1,255)
B.bn=new A.iB(255)
B.p=new A.co("FINE",500)
B.m=new A.co("INFO",800)
B.i=new A.co("WARNING",900)
B.O=new A.ad(0,"ping")
B.ap=new A.ad(1,"startSynchronization")
B.az=new A.ad(2,"updateSubscriptions")
B.aA=new A.ad(3,"abortSynchronization")
B.Q=new A.ad(4,"requestEndpoint")
B.R=new A.ad(5,"uploadCrud")
B.aB=new A.ad(6,"customCheckpointRequest")
B.aC=new A.ad(7,"requestCheckpoint")
B.S=new A.ad(8,"invalidCredentialsCallback")
B.T=new A.ad(9,"credentialsCallback")
B.P=new A.ad(10,"prefetchCredentialsCallback")
B.aq=new A.ad(11,"abortRequest")
B.ar=new A.ad(12,"notifySyncStatus")
B.as=new A.ad(13,"handleDiagnostics")
B.at=new A.ad(14,"logEvent")
B.au=new A.ad(15,"sendHttpRequest")
B.av=new A.ad(16,"abortHttpRequest")
B.aw=new A.ad(17,"readResponseChunk")
B.ax=new A.ad(18,"okResponse")
B.ay=new A.ad(19,"errorResponse")
B.bo=s([B.O,B.ap,B.az,B.aA,B.Q,B.R,B.aB,B.aC,B.S,B.T,B.P,B.aq,B.ar,B.as,B.at,B.au,B.av,B.aw,B.ax,B.ay],A.ap("w<ad>"))
B.bp=s([239,191,189],t.t)
B.w=new A.bt(0,"unknown")
B.U=new A.bt(1,"integer")
B.V=new A.bt(2,"bigInt")
B.W=new A.bt(3,"float")
B.X=new A.bt(4,"text")
B.Y=new A.bt(5,"blob")
B.Z=new A.bt(6,"$null")
B.aD=new A.bt(7,"boolean")
B.I=s([B.w,B.U,B.V,B.W,B.X,B.Y,B.Z,B.aD],A.ap("w<bt>"))
B.bq=s([65533],t.t)
B.bg=new A.fd(0,"database")
B.bh=new A.fd(1,"journal")
B.ad=s([B.bg,B.bh],A.ap("w<fd>"))
B.bf=new A.ck("s",0,"opfsShared")
B.bd=new A.ck("i",3,"indexedDb")
B.be=new A.ck("m",4,"inMemory")
B.br=s([B.bf,B.H,B.a7,B.bd,B.be],A.ap("w<ck>"))
B.b9=new A.bQ(0,"ok")
B.ba=new A.bQ(1,"getAutoCommit")
B.bb=new A.bQ(2,"executeBatch")
B.bc=new A.bQ(5,"installBroadcastUpdates")
B.ae=s([B.b9,B.ba,B.bb,B.E,B.F,B.bc],A.ap("w<bQ>"))
B.aj=new A.e6(0,"insert")
B.ak=new A.e6(1,"update")
B.al=new A.e6(2,"delete")
B.bs=s([B.aj,B.ak,B.al],A.ap("w<e6>"))
B.J=s([],t.s)
B.bu=s([],t.t)
B.n=s([],t.c)
B.bt=s([],t.bN)
B.bv=s([B.a8,B.a9],A.ap("w<dO>"))
B.am=new A.cv(0,"opfs")
B.an=new A.cv(1,"indexedDb")
B.bD=new A.cv(2,"inMemory")
B.bw=s([B.am,B.an,B.bD],A.ap("w<cv>"))
B.bA={"iso_8859-1:1987":0,"iso-ir-100":1,"iso_8859-1":2,"iso-8859-1":3,latin1:4,l1:5,ibm819:6,cp819:7,csisolatin1:8,"iso-ir-6":9,"ansi_x3.4-1968":10,"ansi_x3.4-1986":11,"iso_646.irv:1991":12,"iso646-us":13,"us-ascii":14,us:15,ibm367:16,cp367:17,csascii:18,ascii:19,csutf8:20,"utf-8":21}
B.j=new A.hO()
B.bx=new A.bo(B.bA,[B.k,B.k,B.k,B.k,B.k,B.k,B.k,B.k,B.k,B.j,B.j,B.j,B.j,B.j,B.j,B.j,B.j,B.j,B.j,B.j,B.l,B.l],A.ap("bo<j,cW>"))
B.A={}
B.L=new A.bo(B.A,[],A.ap("bo<j,j>"))
B.by=new A.bo(B.A,[],A.ap("bo<j,c>"))
B.K=new A.bo(B.A,[],A.ap("bo<j,@>"))
B.q=new A.ft(11,"simpleSuccessResponse")
B.bz=new A.ft(13,"rowsResponse")
B.bZ=new A.nI(2,"readWriteCreate")
B.ah=new A.hk(!1)
B.ai=new A.N(null,null)
B.N=new A.hl(!1,!1)
B.bB=new A.hn("BEGIN IMMEDIATE","COMMIT","ROLLBACK")
B.bC=new A.f3(B.A,0,A.ap("f3<j>"))
B.bE=new A.fJ("_clientToken@package:http/src/client.dart")
B.v=new A.fJ("reset")
B.ao=new A.oV(0,"rust")
B.bF=A.bl("cM")
B.bG=A.bl("uO")
B.bH=A.bl("mE")
B.bI=A.bl("mF")
B.bJ=A.bl("ni")
B.bK=A.bl("nj")
B.bL=A.bl("nk")
B.bM=A.bl("v")
B.bN=A.bl("k")
B.bO=A.bl("pi")
B.bP=A.bl("pj")
B.bQ=A.bl("pk")
B.bR=A.bl("be")
B.bS=new A.fQ("DELETE",2,"delete")
B.bT=new A.fQ("PATCH",1,"patch")
B.bU=new A.fQ("PUT",0,"put")
B.aE=new A.ju(!1)
B.bV=new A.c5(14)
B.bW=new A.c5(522)
B.bX=new A.c5(778)
B.f=new A.c7(null,null,null,null,null,null,null,null,null,null,null,null,null,null,null,null)
B.aF=new A.eC("canceled")
B.aG=new A.eC("dormant")
B.aH=new A.eC("listening")
B.aI=new A.eC("paused")})();(function staticFields(){$.rI=null
$.dx=A.u([],t.hf)
$.CY=null
$.wD=null
$.wa=null
$.w9=null
$.yk=null
$.yd=null
$.yt=null
$.u7=null
$.uj=null
$.vP=null
$.rV=A.u([],A.ap("w<t<k>?>"))
$.eM=null
$.hE=null
$.hF=null
$.vF=!1
$.o=B.f
$.x9=null
$.xa=null
$.xb=null
$.xc=null
$.vg=A.qJ("_lastQuoRemDigits")
$.vh=A.qJ("_lastQuoRemUsed")
$.fZ=A.qJ("_lastRemUsed")
$.vi=A.qJ("_lastRem_nsh")
$.x4=""
$.x5=null
$.eL=0
$.eI=A.S(t.N,t.S)
$.ww=0
$.Ai=A.S(t.N,t.W)
$.xT=null
$.tF=null})();(function lazyInitializers(){var s=hunkHelpers.lazyFinal,r=hunkHelpers.lazy
s($,"Em","yG",()=>A.ub("_$dart_dartClosure"))
s($,"El","dD",()=>A.ub("_$dart_dartClosure_dartJSInterop"))
s($,"Fk","zc",()=>B.f.ov(new A.uw(),t.p8))
s($,"Fe","z9",()=>A.u([new J.is()],A.ap("w<fA>")))
s($,"ED","yK",()=>A.c4(A.ph({
toString:function(){return"$receiver$"}})))
s($,"EE","yL",()=>A.c4(A.ph({$method$:null,
toString:function(){return"$receiver$"}})))
s($,"EF","yM",()=>A.c4(A.ph(null)))
s($,"EG","yN",()=>A.c4(function(){var $argumentsExpr$="$arguments$"
try{null.$method$($argumentsExpr$)}catch(q){return q.message}}()))
s($,"EJ","yQ",()=>A.c4(A.ph(void 0)))
s($,"EK","yR",()=>A.c4(function(){var $argumentsExpr$="$arguments$"
try{(void 0).$method$($argumentsExpr$)}catch(q){return q.message}}()))
s($,"EI","yP",()=>A.c4(A.x1(null)))
s($,"EH","yO",()=>A.c4(function(){try{null.$method$}catch(q){return q.message}}()))
s($,"EM","yT",()=>A.c4(A.x1(void 0)))
s($,"EL","yS",()=>A.c4(function(){try{(void 0).$method$}catch(q){return q.message}}()))
s($,"EP","vW",()=>A.B9())
s($,"Eq","cJ",()=>$.zc())
s($,"Ep","yH",()=>A.Bs(!1,B.f,t.y))
s($,"Fd","z8",()=>A.B6())
s($,"EZ","yZ",()=>A.An(4096))
s($,"EX","yX",()=>new A.tp().$0())
s($,"EY","yY",()=>new A.to().$0())
s($,"EQ","yU",()=>A.Al(A.vB(A.u([-2,-2,-2,-2,-2,-2,-2,-2,-2,-2,-2,-2,-2,-2,-2,-2,-2,-2,-2,-2,-2,-2,-2,-2,-2,-2,-2,-2,-2,-2,-2,-2,-2,-2,-2,-2,-2,-1,-2,-2,-2,-2,-2,62,-2,62,-2,63,52,53,54,55,56,57,58,59,60,61,-2,-2,-2,-1,-2,-2,-2,0,1,2,3,4,5,6,7,8,9,10,11,12,13,14,15,16,17,18,19,20,21,22,23,24,25,-2,-2,-2,-2,63,-2,26,27,28,29,30,31,32,33,34,35,36,37,38,39,40,41,42,43,44,45,46,47,48,49,50,51,-2,-2,-2,-2,-2],t.t))))
s($,"EV","cg",()=>A.qA(0))
s($,"EU","kN",()=>A.qA(1))
s($,"ES","vY",()=>$.kN().by(0))
s($,"ER","vX",()=>A.qA(1e4))
r($,"ET","yV",()=>A.at("^\\s*([+-]?)((0x[a-f0-9]+)|(\\d+)|([a-z0-9]+))\\s*$",!1))
s($,"EW","yW",()=>typeof FinalizationRegistry=="function"?FinalizationRegistry:null)
s($,"F1","eT",()=>A.kI(B.bN))
r($,"F8","kO",()=>new A.tM().$0())
r($,"F5","z3",()=>new A.tK().$0())
s($,"F4","z2",()=>Symbol("jsBoxedDartObjectProperty"))
s($,"Eu","yI",()=>{var q=new A.rH(A.Aj(8))
q.kK()
return q})
s($,"Ej","yF",()=>A.at("^[\\w!#%&'*+\\-.^`|~]+$",!0))
s($,"F0","z_",()=>A.at('["\\x00-\\x1F\\x7F]',!0))
s($,"Fl","zd",()=>A.at('[^()<>@,;:"\\\\/[\\]?={} \\t\\x00-\\x1F\\x7F]+',!0))
s($,"F7","z4",()=>A.at("(?:\\r\\n)?[ \\t]+",!0))
s($,"Fa","z6",()=>A.at('"(?:[^"\\x00-\\x1F\\x7F\\\\]|\\\\.)*"',!0))
s($,"F9","z5",()=>A.at("\\\\(.)",!0))
s($,"Fj","zb",()=>A.at('[()<>@,;:"\\\\/\\[\\]?={} \\t\\x00-\\x1F\\x7F]',!0))
s($,"Fm","ze",()=>A.at("(?:"+$.z4().a+")*",!0))
s($,"Er","uL",()=>A.v3(""))
s($,"Fh","w_",()=>new A.lR($.vU()))
s($,"EA","yJ",()=>new A.nK(A.at("/",!0),A.at("[^/]$",!0),A.at("^/",!0)))
s($,"EC","kM",()=>new A.pY(A.at("[/\\\\]",!0),A.at("[^/\\\\]$",!0),A.at("^(\\\\\\\\[^\\\\]+\\\\[^\\\\/]+|[a-zA-Z]:[/\\\\])",!0),A.at("^[/\\\\](?![/\\\\])",!0)))
s($,"EB","hI",()=>new A.pu(A.at("/",!0),A.at("(^[a-zA-Z][-+.a-zA-Z\\d]*://|[^/])$",!0),A.at("[a-zA-Z][-+.a-zA-Z\\d]*://[^/]*",!0),A.at("^/",!0)))
s($,"Ez","vU",()=>A.AP())
s($,"Fg","vZ",()=>A.CR())
s($,"F6","cK",()=>$.vZ())
s($,"F3","z1",()=>A.wr(A.yl(),"SharedWorkerGlobalScope"))
s($,"F2","z0",()=>A.wr(A.yl(),"DedicatedWorkerGlobalScope"))
s($,"Ek","kL",()=>$.yI())
s($,"EN","vV",()=>new A.ii(new WeakMap()))
s($,"Ff","za",()=>A.Ag(A.u([A.v9("files"),A.v9("blocks")],t.s)))
s($,"En","uK",()=>{var q,p,o=A.S(t.N,A.ap("dO"))
for(q=0;q<2;++q){p=B.bv[q]
o.m(0,p.c,p)}return o})
s($,"Fb","z7",()=>A.Aw())
r($,"EO","hJ",()=>{var q="navigator"
return A.A8(A.A9(A.ud(A.yw(),q),A.v9("locks")))?A.ud(A.ud(A.yw(),q),"locks"):null})})();(function nativeSupport(){!function(){var s=function(a){var m={}
m[a]=1
return Object.keys(hunkHelpers.convertToFastObject(m))[0]}
v.getIsolateTag=function(a){return s("___dart_"+a+v.isolateTag)}
var r="___dart_isolate_tags_"
var q=Object[r]||(Object[r]=Object.create(null))
var p="_ZxYxX"
for(var o=0;;o++){var n=s(p+"_"+o+"_")
if(!(n in q)){q[n]=1
v.isolateTag=n
break}}v.dispatchPropertyName=v.getIsolateTag("dispatch_record")}()
hunkHelpers.setOrUpdateInterceptorsByTag({SharedArrayBuffer:A.dW,ArrayBuffer:A.bD,ArrayBufferView:A.fv,DataView:A.fu,Float32Array:A.iF,Float64Array:A.iG,Int16Array:A.iH,Int32Array:A.iI,Int8Array:A.iJ,Uint16Array:A.iK,Uint32Array:A.fw,Uint8ClampedArray:A.fx,CanvasPixelArray:A.fx,Uint8Array:A.d2})
hunkHelpers.setOrUpdateLeafTags({SharedArrayBuffer:true,ArrayBuffer:true,ArrayBufferView:false,DataView:true,Float32Array:true,Float64Array:true,Int16Array:true,Int32Array:true,Int8Array:true,Uint16Array:true,Uint32Array:true,Uint8ClampedArray:true,CanvasPixelArray:true,Uint8Array:false})
A.dX.$nativeSuperclassTag="ArrayBufferView"
A.he.$nativeSuperclassTag="ArrayBufferView"
A.hf.$nativeSuperclassTag="ArrayBufferView"
A.cq.$nativeSuperclassTag="ArrayBufferView"
A.hg.$nativeSuperclassTag="ArrayBufferView"
A.hh.$nativeSuperclassTag="ArrayBufferView"
A.b2.$nativeSuperclassTag="ArrayBufferView"})()
Function.prototype.$0=function(){return this()}
Function.prototype.$1=function(a){return this(a)}
Function.prototype.$4=function(a,b,c,d){return this(a,b,c,d)}
Function.prototype.$2=function(a,b){return this(a,b)}
Function.prototype.$3=function(a,b,c){return this(a,b,c)}
Function.prototype.$1$4=function(a,b,c,d){return this(a,b,c,d)}
Function.prototype.$2$5=function(a,b,c,d,e){return this(a,b,c,d,e)}
Function.prototype.$3$6=function(a,b,c,d,e,f){return this(a,b,c,d,e,f)}
Function.prototype.$3$4=function(a,b,c,d){return this(a,b,c,d)}
Function.prototype.$2$4=function(a,b,c,d){return this(a,b,c,d)}
Function.prototype.$5=function(a,b,c,d,e){return this(a,b,c,d,e)}
Function.prototype.$2$0=function(){return this()}
Function.prototype.$1$1=function(a){return this(a)}
Function.prototype.$1$0=function(){return this()}
Function.prototype.$2$1=function(a){return this(a)}
Function.prototype.$1$2=function(a,b){return this(a,b)}
convertAllToFastObject(w)
convertToFastObject($);(function(a){if(typeof document==="undefined"){a(null)
return}if(typeof document.currentScript!="undefined"){a(document.currentScript)
return}var s=document.scripts
function onLoad(b){for(var q=0;q<s.length;++q){s[q].removeEventListener("load",onLoad,false)}a(b.target)}for(var r=0;r<s.length;++r){s[r].addEventListener("load",onLoad,false)}})(function(a){v.currentScript=a
var s=A.DV
if(typeof dartMainRunner==="function"){dartMainRunner(s,[])}else{s([])}})})()
//# sourceMappingURL=powersync_db.worker.js.map
