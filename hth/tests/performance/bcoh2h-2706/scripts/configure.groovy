import java.time.LocalDate
import java.nio.file.Files
import org.apache.jmeter.services.FileServer

try {
    def setting = { String name -> props.getProperty(name)?.trim() ?: vars.get(name)?.trim() ?: '' }
    def require = { boolean condition, String message ->
        if (!condition) throw new IllegalArgumentException(message)
    }
    def available = ['SINGLE', 'AIO-2', 'AIO-5', 'AIO-10', 'AIO-20']
    String scenario = setting('scenario').toUpperCase(Locale.ROOT)
    require(scenario == 'ALL' || scenario in available, 'Select ALL, SINGLE, AIO-2, AIO-5, AIO-10 or AIO-20')
    def groups = scenario == 'ALL' ? available : [scenario]
    def datasets = [:]
    def metrics = [:]
    groups.each { group ->
        String prefix = group.toLowerCase(Locale.ROOT).replace('-', '_')
        String account = setting(prefix + '_account')
        String expected = setting(prefix + '_expected')
        require(!account.isEmpty(), 'Set ' + prefix + '_account')
        require(!expected || (expected.isInteger() && expected.toInteger() >= 0), 'Invalid ' + prefix + '_expected')
        require(!datasets.values().any { it.account == account }, 'Supply a distinct account for each group')
        datasets[group] = [account: account, expected: expected]
        ['First', 'Subsequent'].each { pageClass ->
            metrics[group + ' ' + pageClass] = [attempts: 0, errors: 0, elapsed: []]
        }
    }
    URI origin = new URI(setting('base_url'))
    require(origin.scheme in ['http','https'] && origin.host && !origin.userInfo && !origin.query &&
            !origin.fragment && origin.path in ['', '/'], 'Set base_url to the gateway origin')
    vars.put('protocol', origin.scheme)
    vars.put('host', origin.host)
    vars.put('port', String.valueOf(origin.port < 0 ? (origin.scheme == 'https' ? 443 : 80) : origin.port))
    ['endpoint', 'account_type', 'currency', 'from_date', 'to_date', 'signing_path',
     'page_size', 'warmup_journeys', 'measured_journeys', 'max_pages', 'success_code'].each { name ->
        vars.put(name, setting(name))
    }
    require(vars.get('endpoint').startsWith('/') && !vars.get('endpoint').contains('?') &&
            !vars.get('endpoint').contains('#'), 'Set endpoint to the inquiry path')
    require(!LocalDate.parse(vars.get('from_date')).isAfter(LocalDate.parse(vars.get('to_date'))),
            'from_date must be on or before to_date')
    def integer = { String name, int min, int max ->
        String value = vars.get(name)
        require(value.isInteger() && value.toInteger() >= min && value.toInteger() <= max, 'Invalid ' + name)
        value.toInteger()
    }
    integer('page_size', 1, 50)
    integer('max_pages', 1, Integer.MAX_VALUE)
    int warmup = integer('warmup_journeys', 0, Integer.MAX_VALUE)
    int measured = integer('measured_journeys', 1, Integer.MAX_VALUE)
    int perGroup = Math.addExact(warmup, measured)
    vars.put('journeys_per_group', perGroup.toString())
    vars.put('total_journeys', String.valueOf(Math.multiplyExact(perGroup, groups.size())))
    vars.putObject('selected_groups', groups)
    File directory = new File(setting('results_dir') ?: 'results')
    if (!directory.isAbsolute()) directory = new File(FileServer.getFileServer().getBaseDir(), directory.path)
    Files.createDirectories(directory.toPath())
    vars.putObject('result_dir', Files.createTempDirectory(directory.toPath(), 'run-'))
    vars.putObject('datasets', datasets)
    vars.putObject('metrics', metrics)
    SampleResult.setIgnore()
} catch (Exception e) {
    SampleResult.setSuccessful(false)
    SampleResult.setResponseCode('CONFIG_FAILED')
    SampleResult.setResponseMessage(e.message)
    SampleResult.setStopTest(true)
    log.error('BCOH2H-2706 configuration failed: ' + e.message)
}
