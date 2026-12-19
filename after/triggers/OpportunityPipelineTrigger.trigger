trigger OpportunityPipelineTrigger on Opportunity (
    after insert,
    after update,
    after delete,
    after undelete
) {
    OpportunityPipelineHandler.run(Trigger.new, Trigger.oldMap);
}
