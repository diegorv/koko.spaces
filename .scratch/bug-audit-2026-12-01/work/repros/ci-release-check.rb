# Offline truth table for the existing Main nightly-admission scalar.
# No Actions runner, network, files to publish, certificates, or app required.
require 'yaml'
workflow = YAML.load_file('.github/workflows/main.yml')
gate = workflow.fetch('jobs').fetch('nightly').fetch('if').strip
changes = workflow.fetch('jobs').fetch('changes').fetch('outputs').fetch('app')
abort 'Review fixture against updated workflow' unless changes.include?("github.event_name == 'workflow_dispatch' && 'true'")
# For workflow_dispatch the original event has no head commit. String
# functions receive the empty string for a missing property.
atoms = {
  "needs.changes.outputs.app == 'true'" => true,
  "!contains(github.event.head_commit.message, '[skip nightly]')" => true,
}
errors = 0
%w[refs/heads/main refs/heads/fixture].each do |ref|
  terms = atoms.merge("github.ref == 'refs/heads/main'" => ref == 'refs/heads/main')
  admitted = gate.split(/\s*&&\s*/).all? { |term| terms.fetch(term.strip) }
  expected = ref == 'refs/heads/main'
  puts "dispatch #{ref}: signed nightly eligible=#{admitted} expected=#{expected}"
  errors += 1 if admitted != expected
end
exit errors
