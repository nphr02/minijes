@AbapCatalog.viewEnhancementCategory: [#NONE]
@AccessControl.authorizationCheck: #NOT_REQUIRED
@EndUserText.label: 'Attachments interface view'
@Metadata.ignorePropagatedAnnotations: true
define view entity ZMJES_I_ATTACH as select from zmjes_attach
association to parent ZMJES_I_HEADER as _Header on $projection.Jesid = _Header.JesId
{
    key jesid as Jesid,
    key attid as Attid,
    filecontent as Filecontent,
    mimetype as Mimetype,
    filename as Filename,
    @Semantics.user.createdBy: true    
    createdby as Createdby,
    @Semantics.systemDateTime.createdAt: true
    createdat as Createdat,
    _Header
}
