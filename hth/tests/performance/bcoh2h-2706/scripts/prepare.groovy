import groovy.json.JsonOutput
import org.apache.jmeter.protocol.http.control.Header
import java.security.KeyFactory
import java.security.Signature
import java.security.spec.PKCS8EncodedKeySpec

try {
def get = { String name, String fallback = '' -> props.getProperty(name)?.trim() ?: vars.get(name)?.trim() ?: fallback }
int page = vars.get('page_no').toInteger() + 1
vars.put('page_no', page.toString())
String pageClass = page == 1 ? 'First' : 'Subsequent'
vars.put('page_class', pageClass)
String label = vars.get('group') + ' ' + pageClass
sampler.setName(vars.get('phase') == 'warmup' ? 'Warm-up ' + label : label)
def body=[accountNumber:vars.get('account'),fromDate:vars.get('from_date'),toDate:vars.get('to_date'),pageSize:vars.get('page_size') as int]
['account_type':'accountType','currency':'currency'].each{k,v -> if(vars.get(k)) body[v]=vars.get(k)}
if (page > 1) body.cursor = vars.getObject('continuation')
vars.put('body',JsonOutput.toJson(body))
vars.put('message_id',UUID.randomUUID().toString())
def hm=new org.apache.jmeter.protocol.http.control.HeaderManager()
def add={k,v -> if(v) hm.add(new Header(k,v.toString()))}
add('Content-Type','application/json'); add('Accept','application/json')
add('Channel',get('channel','HTH')); add('Message-Id',vars.get('message_id'))
def tokenSource = props.getProperty('token_source')?.trim() ?: vars.get('token_source')?.trim() ?: 'login'
def auth = tokenSource == 'login' ? props.get('bcoh2h2706.run_auth') : null
def token = tokenSource == 'env' ? System.getenv('HTH_TOKEN')?.trim() : auth?.token
assert token: 'HTH token is missing'
def prefix=auth ? 'Bearer' : get('auth_prefix','Bearer').trim()
add('Authorization',prefix ? prefix+' '+token : token)
def extra=get('headers_file') ?: vars.get('headers_file')?.trim()
if(extra){ def h=new Properties(); new File(extra).withInputStream{h.load(it)}; h.each{k,v -> add(k,v)} }
def mode=get('auth_mode','signed')
assert mode in ['signed','token']: 'auth_mode must be signed or token'
if(mode=='signed'){
 def client=auth?.client ?: (props.getProperty('client_id')?.trim() ?: vars.get('client_id')?.trim() ?: System.getenv('HTH_CLIENT_ID'))
 assert client: 'client_id is required for BFF signing'
 def key=auth?.key ?: vars.getObject('signingKey')
 if(!key){
  def file=props.getProperty('private_key_file')?.trim() ?: vars.get('private_key_file')?.trim() ?: System.getenv('HTH_PRIVATE_KEY_FILE')
  assert file: 'private_key_file is required for signed mode'
  def pem=new File(file).getText('UTF-8')
  assert pem.contains('BEGIN PRIVATE KEY'): 'Use PKCS8 PEM RSA private key'
  def der=Base64.decoder.decode(pem.replaceAll(/-----[^-]+-----/,'').replaceAll(/\s/,''))
  key=KeyFactory.getInstance('RSA').generatePrivate(new PKCS8EncodedKeySpec(der)); vars.putObject('signingKey',key)
 }
 def time=String.valueOf(System.currentTimeMillis()-(get('clock_skew_ms','1000') as long))
 def path=vars.get('signing_path') ?: vars.get('endpoint').replaceFirst('^.*?/hth/apis/', '/')
 def content='POST\n'+path+'\n\n'+time+'\n'+vars.get('body')
 def signer=Signature.getInstance('SHA256withRSA'); signer.initSign(key); signer.update(content.getBytes('UTF-8'))
 add('Client-Id',client); add('Request-Time',time); add('Request-Sign',Base64.encoder.encodeToString(signer.sign()))
}
sampler.setProperty(new org.apache.jmeter.testelement.property.TestElementProperty(org.apache.jmeter.protocol.http.sampler.HTTPSamplerBase.HEADER_MANAGER,hm))
// Optional dynamic gateway/DPoP hook: receives sampler, vars, props; never log credentials.
if(get('auth_hook')) new GroovyShell(this.binding).evaluate(new File(get('auth_hook')))

} catch(Throwable e) {
 vars.put("journey_error","Request preparation failed: "+e.class.simpleName)
 if (e instanceof org.apache.jorphan.util.JMeterStopThreadException) throw e
 throw new org.apache.jorphan.util.JMeterStopThreadException("Request preparation failed; check local credentials/configuration")
}
