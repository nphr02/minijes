@AccessControl.authorizationCheck: #NOT_REQUIRED
@EndUserText.label: 'Requestor App Comments projection view'
@Metadata.ignorePropagatedAnnotations: true
@Metadata.allowExtensions: true
define view entity ZMJES_C_REQ_COMMENTS as projection on ZMJES_I_COMMENTS
{
    key Jesid,
    key CommentId,
    CommentText,
    Createdat,
    Createdby,
    /* Associations */
    _Header : redirected to parent ZMJES_C_REQ_HEADER
}
