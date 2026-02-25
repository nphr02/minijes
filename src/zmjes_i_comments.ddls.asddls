@AbapCatalog.viewEnhancementCategory: [#NONE]
@AccessControl.authorizationCheck: #NOT_REQUIRED
@EndUserText.label: 'Journal Entry Comments Interface view'
@Metadata.ignorePropagatedAnnotations: true
@ObjectModel.usageType:{
    serviceQuality: #X,
    sizeCategory: #S,
    dataClass: #MIXED
}
define view entity ZMJES_I_COMMENTS as select from zmjes_comments
association to parent ZMJES_I_HEADER as _Header on $projection.Jesid = _Header.JesId
{
    key jesid as Jesid,
    key comment_id as CommentId,
    comment_text as CommentText,
    @Semantics.systemDateTime.createdAt: true
    createdat as Createdat,
    @Semantics.user.createdBy: true
    createdby as Createdby,
    _Header
}
