import java.nio.file.Files

def path = vars.getObject('result_dir').resolve('page-metrics.csv')
Files.newBufferedWriter(path).withCloseable { writer ->
    writer.writeLine('group,page_class,requests,successes,errors,error_rate_pct,p95_success_ms')
    vars.getObject('metrics').each { label, bucket ->
        def (group, pageClass) = label.split(' ')
        def times = bucket.elapsed.sort()
        String rate = bucket.attempts ? String.format(Locale.ROOT, '%.2f', 100d * bucket.errors / bucket.attempts) : ''
        def p95 = times ? times[(int) Math.ceil(0.95d * times.size()) - 1] : ''
        writer.writeLine([group, pageClass, bucket.attempts, times.size(), bucket.errors, rate, p95].join(','))
    }
}
log.info('BCOH2H-2706 measured page metrics: ' + path.toAbsolutePath())
SampleResult.setIgnore()
