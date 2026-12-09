int index = (vars.get('journey_index') ?: '0').toInteger()
int perGroup = vars.get('journeys_per_group').toInteger()
String group = vars.getObject('selected_groups')[index.intdiv(perGroup)]
int iteration = index % perGroup + 1
def dataset = vars.getObject('datasets')[group]
vars.put('group', group)
vars.put('journey_index', String.valueOf(index + 1))
vars.put('journey_no', iteration.toString())
vars.put('phase', iteration <= vars.get('warmup_journeys').toInteger() ? 'warmup' : 'measure')
vars.put('account', dataset.account)
vars.put('expected_count', dataset.expected)
vars.put('page_no', '0')
vars.put('total', '0')
vars.put('more', 'true')
vars.remove('continuation')
vars.remove('last_timestamp')
SampleResult.setIgnore()
