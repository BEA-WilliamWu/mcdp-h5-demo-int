import groovy.json.JsonSlurper
import java.time.LocalDate
import java.time.LocalTime

String label = vars.get('group') + ' ' + vars.get('page_class')
boolean measured = vars.get('phase') == 'measure'
prev.setSampleLabel(measured ? label : 'Warm-up ' + label)
String failure = null
def require = { boolean condition, String message ->
    if (!condition) throw new IllegalStateException(message)
}
try {
    require(prev.isSuccessful() && prev.getResponseCode() == '200', 'HTTP or transport failure')
    def reply = new JsonSlurper().setCheckDates(false).parseText(prev.getResponseDataAsString())
    require(reply.responseCode?.toString() == vars.get('success_code'), 'Non-success business response')
    require(reply.accountNumber == vars.get('account'), 'Unexpected response account')
    def page = reply.pagination
    require(page instanceof Map && page.transactions instanceof List && page.hasMoreData instanceof Boolean,
            'Invalid pagination response')
    def rows = page.transactions
    require(rows.size() <= vars.get('page_size').toInteger(), 'Page exceeds requested size')
    def last = vars.getObject('last_timestamp')
    rows.each { row ->
        def date = LocalDate.parse(row.date)
        require(row.date >= vars.get('from_date') && row.date <= vars.get('to_date'), 'Transaction date outside query window')
        String time = row.time
        if (time ==~ /[0-9]{1,6}/) {
            String digits = time.padLeft(6, '0')
            time = digits[0..1] + ':' + digits[2..3] + ':' + digits[4..5]
        }
        def stamp = date.atTime(LocalTime.parse(time))
        require(last == null || !stamp.isAfter(last), 'Transaction time increased across ordered rows')
        last = stamp
        if (vars.get('currency')) require(row.currency == vars.get('currency'), 'Unexpected currency')
    }
    vars.putObject('last_timestamp', last)
    long total = vars.get('total').toLong() + rows.size()
    vars.put('total', total.toString())
    String expected = vars.get('expected_count')
    if (expected) require(total <= expected.toLong(), 'Traversal exceeded reconciled row count')
    if (page.hasMoreData) {
        require(!rows.isEmpty(), 'Empty page advertised more data')
        def next = page.nextCursor
        require(next != null && !(next instanceof String && next.isEmpty()), 'Missing continuation')
        require(vars.get('page_no').toInteger() < vars.get('max_pages').toInteger(), 'Reached max_pages before completion')
        vars.putObject('continuation', next)
    } else {
        if (expected) require(total == expected.toLong(), 'Final total differs from reconciled row count')
    }
    vars.put('more', page.hasMoreData.toString())
} catch (Exception e) {
    failure = e instanceof IllegalStateException ? e.message : 'Invalid inquiry response or transaction timestamp'
    AssertionResult.setFailure(true)
    AssertionResult.setFailureMessage(failure)
    vars.put('more', 'false')
}

if (measured) {
    def bucket = vars.getObject('metrics')[label]
    bucket.attempts++
    if (failure != null) bucket.errors++
    else bucket.elapsed.add(prev.getTime())
} else {
    if (failure != null) log.warn('Warm-up failed for ' + label + ': ' + failure)
    prev.setIgnore()
}
