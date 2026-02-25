CLASS lhc_zmjes_i_header DEFINITION INHERITING FROM cl_abap_behavior_handler.

PUBLIC SECTION.

 TYPES: BEGIN OF ty_temp_key,
             jesid TYPE zmjes_jesid,
             cid TYPE abp_behv_cid,
             pid TYPE abp_behv_pid,
           END OF ty_temp_key,

 tt_temp_key TYPE STANDARD TABLE OF ty_temp_key WITH DEFAULT KEY.

CLASS-DATA: temp_key     TYPE tt_temp_key.

  PRIVATE SECTION.

    METHODS get_instance_authorizations FOR INSTANCE AUTHORIZATION
      IMPORTING keys REQUEST requested_authorizations FOR zmjes_i_header RESULT result.
    METHODS post FOR MODIFY
      IMPORTING keys FOR ACTION zmjes_i_header~post.
    METHODS executeposting FOR DETERMINE ON SAVE
      IMPORTING keys FOR zmjes_i_header~executeposting.
    METHODS earlynumbering_cba_item FOR NUMBERING
      IMPORTING entities FOR CREATE zmjes_i_header\_item.

    METHODS earlynumbering_create FOR NUMBERING
      IMPORTING entities FOR CREATE zmjes_i_header.

ENDCLASS.

CLASS lhc_zmjes_i_header IMPLEMENTATION.

  METHOD get_instance_authorizations.
    sy-subrc = 0.
  ENDMETHOD.

  METHOD earlynumbering_create.

    DATA: lv_latest_num   TYPE cl_numberrange_runtime=>nr_number,
          lv_returned_qty TYPE cl_numberrange_runtime=>nr_returned_quantity.

    " Filtrar entidades que no tengan ID asignado
    DATA(lt_entities) = entities.
    DELETE lt_entities WHERE jesid IS NOT INITIAL.

    IF lt_entities IS NOT INITIAL.


      TRY.
          " Obtener el siguiente número del rango '01' de tu objeto 'ZMJES_JID'
          cl_numberrange_runtime=>number_get(
            EXPORTING
              nr_range_nr       = '01'
              object            = 'ZMJES_JID'
              quantity          = CONV #( lines( lt_entities ) )
            IMPORTING
              number            = lv_latest_num
              returned_quantity = lv_returned_qty
          ).
        CATCH cx_number_ranges INTO DATA(lx_error).

          DATA(w_range_fail) = abap_true.

      ENDTRY.

      " Calcular y asignar los números a cada nueva instancia
      DATA lv_curr_num TYPE zmjes_jesid.

      lv_curr_num = lv_latest_num - lv_returned_qty.

    ENDIF.

    LOOP AT entities INTO DATA(ls_entity).

      IF ls_entity-jesid IS INITIAL.

        IF w_range_fail EQ abap_true.

          APPEND VALUE #( %cid = ls_entity-%cid
                  %msg = lx_error ) TO reported-zmjes_i_header.

          " 2. Llenar FAILED para informar al framework que no se pudo procesar
          " ESTO EVITA EL DUMP
          APPEND VALUE #( %cid = ls_entity-%cid
                          %is_draft = ls_entity-%is_draft
                          %fail-cause = if_abap_behv=>cause-not_found ) TO failed-zmjes_i_header.


        ELSE.

          lv_curr_num += 1.

          APPEND VALUE #( %cid = ls_entity-%cid %is_draft = ls_entity-%is_draft jesid = |{ lv_curr_num ALPHA = IN }| ) TO mapped-zmjes_i_header.

        ENDIF.

      ELSE.

        APPEND CORRESPONDING #( ls_entity ) TO mapped-zmjes_i_header.

      ENDIF.

    ENDLOOP.

  ENDMETHOD.

  METHOD earlynumbering_cba_item.

    " 1. Leer los ítems que ya existen para estos Headers (en Draft y Active)
    " Usamos el nombre de la entidad ZMJES_I_HEADER ya que no tiene alias.
    READ ENTITIES OF zmjes_i_header IN LOCAL MODE
      ENTITY zmjes_i_header BY \_item
      FIELDS ( accountingdocumentitem )
      WITH CORRESPONDING #( entities )
      RESULT DATA(lt_existing_items).

    LOOP AT entities INTO DATA(ls_header_entity).

      " 2. Determinar el último número utilizado para este Header específico
      DATA(lv_max_item) = 0.

      LOOP AT lt_existing_items INTO DATA(ls_existing)
        WHERE jesid = ls_header_entity-jesid.
        " Convertimos a entero para comparar y sumar
        IF ls_existing-accountingdocumentitem > lv_max_item.
          lv_max_item = ls_existing-accountingdocumentitem.
        ENDIF.
      ENDLOOP.

      " 3. Asignar nuevos números incrementales
      LOOP AT ls_header_entity-%target INTO DATA(ls_new_item).
        lv_max_item += 1.

        " Formateo ALPHA fuera del constructor VALUE
        DATA(lv_formatted_item) = CONV zmjes_itemno( lv_max_item ).

        lv_formatted_item = |{ lv_formatted_item ALPHA = IN }|.

        APPEND VALUE #(
            %cid                   = ls_new_item-%cid
            %is_draft              = ls_header_entity-%is_draft
            jesid                  = ls_header_entity-jesid
            accountingdocumentitem = lv_formatted_item
        ) TO mapped-zmjes_i_item.
      ENDLOOP.

    ENDLOOP.

  ENDMETHOD.

  METHOD post.

    " 1. Leer las cabeceras para los keys
    READ ENTITIES OF zmjes_i_header IN LOCAL MODE
      ENTITY zmjes_i_header
      ALL FIELDS WITH
      CORRESPONDING #( keys )
      RESULT DATA(lt_headers).

    IF lt_headers IS INITIAL.
      EXIT.
    ENDIF.

    LOOP AT lt_headers INTO DATA(ls_header).
      "2. Update del campo status a '05' para indicar que se esta procesando el posteo
      MODIFY ENTITIES OF zmjes_i_header IN LOCAL MODE
      ENTITY zmjes_i_header
      UPDATE FIELDS ( status )
      WITH VALUE #( ( jesid = ls_header-jesid %is_draft = ls_header-%is_draft status = '05' )  ).

    ENDLOOP.

*********************************************
**********TRY POSTING WITH BAPI**************
*********************************************
*    DATA: lv_obj_type   TYPE bapiache09-obj_type,
*          lv_obj_key    TYPE bapiache09-obj_key,
*          lv_obj_sys    TYPE bapiache09-obj_sys,
*          ls_doc_header TYPE bapiache09,
*          lt_accountgl  TYPE bapiacgl09_tab,
*          lt_curr       TYPE bapiaccr09_tab,
*          lt_return     TYPE bapiret2_tab,
*          ls_message    TYPE bapi_msg.
*
*    " 1. Leer las cabeceras para los keys
*    READ ENTITIES OF zmjes_i_header IN LOCAL MODE
*      ENTITY zmjes_i_header
*      ALL FIELDS WITH
*      CORRESPONDING #( keys )
*      RESULT DATA(lt_headers).
*
*    IF lt_headers IS INITIAL.
*      EXIT.
*    ENDIF.
*
*    " 2. Leer los items asociados a esas cabeceras
*    READ ENTITIES OF zmjes_i_header IN LOCAL MODE
*      ENTITY zmjes_i_header BY \_item
*      ALL FIELDS WITH
*      CORRESPONDING #( lt_headers )
*      RESULT DATA(lt_items).
*
*    " 3. Llenar los parametros de la BAPI
*    LOOP AT lt_headers INTO DATA(ls_header).
*
*      ls_doc_header-obj_type = 'BKPFF'.
*      ls_doc_header-obj_sys = 'R4D400'.
*      ls_doc_header-bus_act = 'RFBU'.
*      ls_doc_header-username = cl_abap_context_info=>get_user_technical_name( ).
**      ls_doc_header-header_txt = 'Test from BAPI2'.
*      ls_doc_header-comp_code = ls_header-companycode.
*      ls_doc_header-doc_date = ls_header-documentdate.
*      ls_doc_header-pstng_date = ls_header-postingdate.
**      ls_doc_header-fisc_year = ls_header-FiscalYear.
*      ls_doc_header-doc_type = ls_header-accountingdocumenttype.
*      ls_doc_header-fis_period = ls_header-fiscalperiod.
**      ls_doc_header-ref_doc_no = 'TEST001'.
*
*      " Filtrar los items correspondientes a esta cabecera
*      LOOP AT lt_items INTO DATA(ls_item) USING KEY entity
*        WHERE %key-jesid = ls_header-jesid.
*
*        DATA(ls_accountgl) = VALUE bapiacgl09(
*          itemno_acc = ls_item-accountingdocumentitem
*          gl_account = ls_item-glaccount
*        ).
*
*        APPEND ls_accountgl TO lt_accountgl.
*
*
*        DATA(ls_curr) = VALUE bapiaccr09(
*          itemno_acc = ls_item-accountingdocumentitem
*          currency   = ls_item-transactioncurrency
*          amt_doccur = ls_item-amountintransactioncurrency
*        ).
*
*        APPEND ls_curr TO lt_curr.
*
*
*      ENDLOOP.
*
*      " 4. Llamar a la BAPI con destination
*      CALL FUNCTION 'BAPI_ACC_DOCUMENT_POST'
*        DESTINATION 'NONE'
*        EXPORTING
*          documentheader        = ls_doc_header
*        IMPORTING
*          obj_type              = lv_obj_type
*          obj_key               = lv_obj_key
*          obj_sys               = lv_obj_sys
*        TABLES
*          accountgl             = lt_accountgl
*          currencyamount        = lt_curr
*          return                = lt_return
*        EXCEPTIONS
*          system_failure        = 1 MESSAGE ls_message
*          communication_failure = 2 MESSAGE ls_message
*          OTHERS                = 3.
*
*      IF sy-subrc EQ 0
*      AND line_exists( lt_return[ type   = 'S' id = 'RW' number = '605' ] ).
*
*        DATA ls_return TYPE bapiret2.
*
*        CALL FUNCTION 'BAPI_TRANSACTION_COMMIT'
*          DESTINATION 'NONE'
*          EXPORTING
*            wait   = 'X'
*          IMPORTING
*            return = ls_return.
*
*        " 5. Si funciono llamar al commit y cargar la tabla de result, la mapped y reported y actualizar los campos en las entidades correspondientes y agregar un comentario de posteo
*        IF sy-subrc = 0.
*
*          " Llenar el resultado exitoso
*          APPEND VALUE #( %is_draft = ls_header-%is_draft
*                          jesid = ls_header-jesid
*                        ) TO mapped-zmjes_i_header.
*
*          APPEND VALUE #( %is_draft = ls_header-%is_draft
*                          jesid    = ls_header-jesid
*                          %msg = new_message_with_text(
*                          severity = if_abap_behv_message=>severity-success
*                          text     = 'Document posted ok' )
*                        ) TO reported-zmjes_i_header.
*
*          ls_header-AccountingDocumentPosted = lv_obj_key(10).
*          ls_header-CompanyCodePosted = lv_obj_key+10(4).
*          ls_header-FiscalYearPosted = lv_obj_key+14(4).
*
*
*
*
*          APPEND VALUE #( %is_draft = ls_header-%is_draft
*                          jesid = ls_header-jesid
*                          %param = CORRESPONDING #( ls_header )
*
*                        ) TO result.
*
*          MODIFY ENTITIES OF zmjes_i_header IN LOCAL MODE
*            ENTITY zmjes_i_header
*            UPDATE FIELDS ( AccountingDocumentPosted CompanyCodePosted FiscalYearPosted )
*            WITH VALUE #( ( JesId = ls_header-JesId %is_draft = ls_header-%is_draft AccountingDocumentPosted = ls_header-AccountingDocumentPosted CompanyCodePosted = ls_header-CompanyCodePosted FiscalYearPosted = ls_header-FiscalYearPosted )  ).
*
*
*        ENDIF.
*
*      ELSE.
*
*" 6. Si fallo llenar reported y failed con los mensajes correspondientes y agregar un comentario de que fallo la BAPI
*
*        LOOP AT lt_return INTO DATA(ls_return_msg).
*
*           APPEND VALUE #( %is_draft = ls_header-%is_draft
*                          jesid    = ls_header-jesid
*                          ) TO failed-zmjes_i_header.
*
*          APPEND VALUE #( %is_draft = ls_header-%is_draft
*                          jesid    = ls_header-jesid
*                          %msg = new_message_with_text(
*                          severity = COND #( WHEN ls_return_msg-type = 'E' THEN if_abap_behv_message=>severity-error
*                                             WHEN ls_return_msg-type = 'W' THEN if_abap_behv_message=>severity-warning
*                                             WHEN ls_return_msg-type = 'I' THEN if_abap_behv_message=>severity-information
*                                             ELSE if_abap_behv_message=>severity-error )
*                          text     = ls_return_msg-message )
*                        ) TO reported-zmjes_i_header.
*
*        ENDLOOP.
*
*
*
*      ENDIF.
*
*
*
*
*
*
*
*
*    ENDLOOP.

*********************************************
*****TRY POSTING WITH STANDARD BO API********
*********************************************
*    DATA: lt_je_deep TYPE TABLE FOR ACTION IMPORT i_journalentrytp~post,
*          lv_cid     TYPE abp_behv_cid.
*
*    " 1. Leer las cabeceras para los keys
*    READ ENTITIES OF zmjes_i_header IN LOCAL MODE
*      ENTITY zmjes_i_header
*      ALL FIELDS WITH
*      CORRESPONDING #( keys )
*      RESULT DATA(lt_headers).
*
*    IF lt_headers IS INITIAL.
*      EXIT.
*    ENDIF.
*
*    " 2. Leer los items asociados a esas cabeceras
*    READ ENTITIES OF zmjes_i_header IN LOCAL MODE
*      ENTITY zmjes_i_header BY \_item
*      ALL FIELDS WITH
*      CORRESPONDING #( lt_headers )
*      RESULT DATA(lt_items).
*
*
*    TRY.
*        lv_cid = to_upper( cl_uuid_factory=>create_system_uuid( )->create_uuid_x16( ) ).
*      CATCH cx_uuid_error.
*        ASSERT 1 = 0.
*    ENDTRY.
*
*    LOOP AT lt_headers INTO DATA(ls_header).
*
*      FREE lt_je_deep.
*
*      APPEND INITIAL LINE TO lt_je_deep ASSIGNING FIELD-SYMBOL(<je_deep>).
*
**      ls_doc_header-obj_type = 'BKPFF'.
**      ls_doc_header-obj_sys = 'R4D400'.
**      ls_doc_header-bus_act = 'RFBU'.
**      ls_doc_header-username = cl_abap_context_info=>get_user_technical_name( ).
***      ls_doc_header-header_txt = 'Test from BAPI2'.
**      ls_doc_header-comp_code = ls_header-companycode.
**      ls_doc_header-doc_date = ls_header-documentdate.
**      ls_doc_header-pstng_date = ls_header-postingdate.
***      ls_doc_header-fisc_year = ls_header-FiscalYear.
**      ls_doc_header-doc_type = ls_header-accountingdocumenttype.
**      ls_doc_header-fis_period = ls_header-fiscalperiod.
***      ls_doc_header-ref_doc_no = 'TEST001'.
*
*
*
*
*      <je_deep>-%cid = lv_cid.
*      <je_deep>-%param = VALUE #(
*      companycode = ls_header-companycode
*      documentreferenceid = 'BKPFF'
*      createdbyuser = cl_abap_context_info=>get_user_technical_name( )
*      businesstransactiontype = 'RFBU'
*      accountingdocumenttype = ls_header-accountingdocumenttype
*      documentdate = ls_header-documentdate
*      postingdate = ls_header-postingdate
**accountingdocumentheadertext = 'RAP rules'
**_glitems = VALUE #( ( glaccountlineitem = |001| glaccount = '0000400000' _currencyamount = VALUE #( ( currencyrole = '00' journalentryitemamount = '-100.55' currency = 'JPY' ) ) )
**( glaccountlineitem = |002| glaccount = '0000400000' _currencyamount = VALUE #( ( currencyrole = '00' journalentryitemamount = '100.55' currency = 'JPY' ) ) ) )
*
*      ).
*
*      LOOP AT lt_items INTO DATA(ls_item) USING KEY entity
*        WHERE %key-jesid = ls_header-jesid.
*
*        APPEND VALUE #( glaccountlineitem = ls_item-accountingdocumentitem
*                        glaccount = ls_item-glaccount
*                        _currencyamount = VALUE #( ( currencyrole = '00' journalentryitemamount = ls_item-amountintransactioncurrency currency = ls_item-transactioncurrency ) )
*                        ) TO <je_deep>-%param-_glitems.
*
*
*      ENDLOOP.
*
*      MODIFY ENTITIES OF i_journalentrytp
*      ENTITY journalentry
*      EXECUTE post FROM lt_je_deep
*      FAILED DATA(ls_failed_deep)
*      REPORTED DATA(ls_reported_deep)
*      MAPPED DATA(ls_mapped_deep).
*
*      IF ls_failed_deep IS NOT INITIAL.
*
*        LOOP AT ls_reported_deep-journalentry ASSIGNING FIELD-SYMBOL(<ls_reported_deep>).
*          DATA(lv_result) = <ls_reported_deep>-%msg->if_message~get_text( ).
*
*        ENDLOOP.
*
*      ELSE.
*
*        " Llenar el resultado exitoso
*        APPEND VALUE #( %is_draft = ls_header-%is_draft
*                        jesid = ls_header-jesid
*                      ) TO mapped-zmjes_i_header.
*
*        APPEND VALUE #( %is_draft = ls_header-%is_draft
*                        jesid    = ls_header-jesid
*                        %msg = new_message_with_text(
*                        severity = if_abap_behv_message=>severity-success
*                        text     = 'Document posted ok' )
*                      ) TO reported-zmjes_i_header.
*
*
*
*        LOOP AT ls_mapped_deep-journalentry INTO DATA(ls_je_mapped).
*          ls_header-accountingdocumentposted = ls_je_mapped-accountingdocument.
*          ls_header-companycodeposted = ls_je_mapped-companycode.
*          ls_header-fiscalyearposted = ls_je_mapped-fiscalyear.
*        ENDLOOP.
*
*
*
*        APPEND VALUE #( "%is_draft = ls_header-%is_draft
*                        jesid = ls_header-jesid
*                        %param = CORRESPONDING #( ls_header )
*
*                      ) TO result.
*
*        MODIFY ENTITIES OF zmjes_i_header IN LOCAL MODE
*          ENTITY zmjes_i_header
*          UPDATE FIELDS ( accountingdocumentposted companycodeposted fiscalyearposted )
*          WITH VALUE #( ( jesid = ls_header-jesid %is_draft = ls_header-%is_draft accountingdocumentposted = ls_header-accountingdocumentposted companycodeposted = ls_header-companycodeposted fiscalyearposted = ls_header-fiscalyearposted )  ).
*
*      ENDIF.
*
*
*    ENDLOOP.



  ENDMETHOD.

  METHOD executeposting.

    DATA: lt_je_deep TYPE TABLE FOR ACTION IMPORT i_journalentrytp~post,
          lv_cid     TYPE abp_behv_cid.

    " 1. Leer las cabeceras para los keys
    READ ENTITIES OF zmjes_i_header IN LOCAL MODE
      ENTITY zmjes_i_header
      ALL FIELDS WITH
      CORRESPONDING #( keys )
      RESULT DATA(lt_headers).

    DELETE lt_headers WHERE status NE '05'.

    IF lt_headers IS INITIAL.
      EXIT.
    ENDIF.

    " 2. Leer los items asociados a esas cabeceras
    READ ENTITIES OF zmjes_i_header IN LOCAL MODE
      ENTITY zmjes_i_header BY \_item
      ALL FIELDS WITH
      CORRESPONDING #( lt_headers )
      RESULT DATA(lt_items).


    TRY.
        lv_cid = to_upper( cl_uuid_factory=>create_system_uuid( )->create_uuid_x16( ) ).
      CATCH cx_uuid_error.
        ASSERT 1 = 0.
    ENDTRY.

    LOOP AT lt_headers INTO DATA(ls_header).

      FREE lt_je_deep.

      APPEND INITIAL LINE TO lt_je_deep ASSIGNING FIELD-SYMBOL(<je_deep>).


      <je_deep>-%cid = lv_cid.
      <je_deep>-%param = VALUE #(
      companycode = ls_header-companycode
      createdbyuser = cl_abap_context_info=>get_user_technical_name( )
      businesstransactiontype = 'RFBU'
      accountingdocumentheadertext = 'SAP'
      accountingdocumenttype = ls_header-accountingdocumenttype
      documentdate = ls_header-documentdate
      postingdate = ls_header-postingdate
  ).

      LOOP AT lt_items INTO DATA(ls_item) USING KEY entity
        WHERE %key-jesid = ls_header-jesid.

        APPEND VALUE #( glaccountlineitem = ls_item-accountingdocumentitem
                        glaccount = ls_item-glaccount
                         _currencyamount = VALUE #( ( currencyrole = '00' journalentryitemamount = ls_item-amountintransactioncurrency currency = ls_item-transactioncurrency ) )
                        ) TO <je_deep>-%param-_glitems.


      ENDLOOP.

      MODIFY ENTITIES OF i_journalentrytp
      ENTITY journalentry
      EXECUTE post FROM lt_je_deep
      FAILED DATA(ls_failed_deep)
      REPORTED DATA(ls_reported_deep)
      MAPPED DATA(ls_mapped_deep).

      IF ls_failed_deep IS NOT INITIAL.

        APPEND VALUE #( %is_draft = ls_header-%is_draft
                  jesid    = ls_header-jesid
                  %msg = new_message_with_text(
                  severity = if_abap_behv_message=>severity-error
                  text     = 'Document posted failed' )
                ) TO reported-zmjes_i_header.

        MODIFY ENTITIES OF zmjes_i_header IN LOCAL MODE
        ENTITY zmjes_i_header
        UPDATE FIELDS ( status )
        WITH VALUE #( ( jesid = ls_header-jesid %is_draft = ls_header-%is_draft status = '07' )  ).

      ELSE.

        DATA ls_temp_key LIKE LINE OF lhc_zmjes_i_header=>temp_key.


        LOOP AT ls_mapped_deep-journalentry INTO DATA(ls_je_mapped).
        ls_temp_key-jesid = ls_header-jesid.
        ls_temp_key-cid = ls_je_mapped-%cid.
        ls_temp_key-pid = ls_je_mapped-%pid.
        APPEND ls_temp_key TO lhc_zmjes_i_header=>temp_key.
      ENDLOOP.




    IF ls_mapped_deep-journalentry IS NOT INITIAL.


        " Llenar el resultado exitoso

        APPEND VALUE #( %is_draft = ls_header-%is_draft
                        jesid    = ls_header-jesid
                        %msg = new_message_with_text(
                        severity = if_abap_behv_message=>severity-success
                        text     = 'Document posted ok' )
                      ) TO reported-zmjes_i_header.



*        LOOP AT ls_mapped_deep-journalentry INTO DATA(ls_je_mapped).
*          ls_header-accountingdocumentposted = ls_je_mapped-accountingdocument.
*          ls_header-companycodeposted = ls_je_mapped-companycode.
*          ls_header-fiscalyearposted = ls_je_mapped-fiscalyear.
*        ENDLOOP.

*
*        MODIFY ENTITIES OF zmjes_i_header IN LOCAL MODE
*          ENTITY zmjes_i_header
*          UPDATE FIELDS ( accountingdocumentposted companycodeposted fiscalyearposted status )
*          WITH VALUE #( ( jesid = ls_header-jesid
*                          %is_draft = ls_header-%is_draft
*                          accountingdocumentposted = ls_header-accountingdocumentposted
*                          companycodeposted = ls_header-companycodeposted
*                          fiscalyearposted = ls_header-fiscalyearposted
*                          status = '06' )
*        ).

      ENDIF.

      ENDIF.


    ENDLOOP.

  ENDMETHOD.

ENDCLASS.


CLASS lsc_zmjes_header DEFINITION INHERITING FROM cl_abap_behavior_saver.
  PROTECTED SECTION.
.
    METHODS save_modified REDEFINITION.


ENDCLASS.

CLASS lsc_zmjes_header IMPLEMENTATION.



  METHOD save_modified.

  IF lhc_zmjes_i_header=>temp_key IS NOT INITIAL.

      LOOP AT lhc_zmjes_i_header=>temp_key INTO DATA(ls_temp_key).
        CONVERT KEY OF i_journalentrytp
          FROM ls_temp_key-pid
          TO FINAL(lv_root_key).

          UPDATE zmjes_header
          SET belnr_posted = @lv_root_key-accountingdocument,
              bukrs_posted = @lv_root_key-companycode,
              gjahr_posted = @lv_root_key-fiscalyear,
              status = '06'
          WHERE jesid = @ls_temp_key-jesid.








          ENDLOOP.

        FREE lhc_zmjes_i_header=>temp_key.

     ENDIF.

  ENDMETHOD.


ENDCLASS.
