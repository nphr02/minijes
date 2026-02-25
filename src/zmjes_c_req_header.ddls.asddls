@AccessControl.authorizationCheck: #NOT_REQUIRED
@EndUserText.label: 'Requestor App Header projection view'
@Metadata.ignorePropagatedAnnotations: true
@Metadata.allowExtensions: true
define root view entity ZMJES_C_REQ_HEADER
  provider contract transactional_query
  as projection on ZMJES_I_HEADER
{
  key JesId,
      Status,
      CompanyCode,
      AccountingDocumentType,
      DocumentDate,
      PostingDate,
      FiscalPeriod,
      TransactionCurrency,
      CreatedBy,
      ApprovedBy,
      CompanyCodePosted,
      AccountingDocumentPosted,
      FiscalYearPosted,
      LastChangedAt,
      LastChangedBy,
      /* Associations */
      _Item : redirected to composition child ZMJES_C_REQ_ITEM,
      _Comments : redirected to composition child ZMJES_C_REQ_COMMENTS,
      _Attachments : redirected to composition child ZMJES_C_REQ_ATTACH
}
