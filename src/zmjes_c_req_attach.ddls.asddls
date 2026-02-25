@AccessControl.authorizationCheck: #NOT_REQUIRED
@EndUserText.label: 'Attachments projection view'
@Metadata.ignorePropagatedAnnotations: true
@Metadata.allowExtensions: true  
define view entity ZMJES_C_REQ_ATTACH as projection on ZMJES_I_ATTACH
{
    key Jesid,
    key Attid,
@Semantics.largeObject: {
  mimeType : 'Mimetype',
  fileName : 'Filename',
  contentDispositionPreference: #INLINE
}    
    Filecontent,
@Semantics.mimeType: true    
    Mimetype,    
    Filename,
    Createdby,
    Createdat,
    /* Associations */
    _Header : redirected to parent ZMJES_C_REQ_HEADER
}
