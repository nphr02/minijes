@AccessControl.authorizationCheck: #NOT_REQUIRED
@EndUserText.label: 'Journal Entry Header Interface view'
@Metadata.ignorePropagatedAnnotations: true
define root view entity ZMJES_I_HEADER
  as select from zmjes_header
  composition [0..*] of ZMJES_I_ITEM    as _Item
  composition [0..*] of ZMJES_I_COMMENTS as _Comments
  composition [0..*] of ZMJES_I_ATTACH as _Attachments
{
  key jesid         as JesId,
      status        as Status,
      bukrs         as CompanyCode,
      blart         as AccountingDocumentType,
      bldat         as DocumentDate,
      budat         as PostingDate,
      monat         as FiscalPeriod,
      waers         as TransactionCurrency,
      createdby     as CreatedBy,
      approvedby    as ApprovedBy,
      bukrs_posted  as CompanyCodePosted,
      belnr_posted  as AccountingDocumentPosted,
      gjahr_posted  as FiscalYearPosted,
      @Semantics.systemDateTime.lastChangedAt: true
      lastchangedat as LastChangedAt,
      @Semantics.user.lastChangedBy: true
      lastchangedby as LastChangedBy,
      _Item,
      _Comments,
      _Attachments
}
