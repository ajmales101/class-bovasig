package com.bov.bovasig.ui.web;

import com.bov.bovasig.ui.model.*;
import com.bov.bovasig.ui.repository.BovasigDbRepository;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.Authentication;
import org.springframework.web.bind.annotation.*;

import java.util.List;

@RestController
@RequestMapping("/api/params")
public class ParametersController {

    private final BovasigDbRepository dbRepo;

    public ParametersController(BovasigDbRepository dbRepo) {
        this.dbRepo = dbRepo;
    }

    // --- BV_PARAMETRII ---
    @GetMapping("/core")
    public List<ParameterDto> listCore(@RequestParam(required = false) String search) {
        return dbRepo.listParameters(search);
    }

    @PostMapping("/core")
    @PreAuthorize("hasRole('ADMIN')")
    public ActionResponseDto createCore(@RequestBody ParameterDto dto, Authentication auth) {
        return dbRepo.saveParameter(dto, "nou", auth.getName());
    }

    @PutMapping("/core/{pk}")
    @PreAuthorize("hasRole('ADMIN')")
    public ActionResponseDto updateCore(@PathVariable long pk, @RequestBody ParameterDto dto, Authentication auth) {
        ParameterDto withPk = new ParameterDto(pk, dto.prId(), dto.prNume(),
                dto.prValoare1Ro(), dto.prValoare2Ro(), dto.prValoare3Ro(),
                dto.prValoare1En(), dto.prValoare2En(), dto.prValoare3En(),
                dto.prCreatDe(), dto.prCreatLa(), dto.prVerificatDe(), dto.prVerificatLa(), dto.prDataI());
        return dbRepo.saveParameter(withPk, "modificare", auth.getName());
    }

    @DeleteMapping("/core/{pk}")
    @PreAuthorize("hasRole('ADMIN')")
    public ActionResponseDto deleteCore(@PathVariable long pk, @RequestParam String prNume, Authentication auth) {
        ParameterDto dto = new ParameterDto(pk, null, prNume, null, null, null, null, null, null, null, null, null, null, null);
        return dbRepo.saveParameter(dto, "stergere", auth.getName());
    }

    // --- BV_TRN_LIMIT_PARAMS ---
    @GetMapping("/trn-limits")
    public List<TrnLimitParamDto> listTrnLimits(@RequestParam(required = false) String search) {
        return dbRepo.listTrnLimitParams(search);
    }

    @PostMapping("/trn-limits")
    @PreAuthorize("hasRole('ADMIN')")
    public ActionResponseDto createTrnLimit(@RequestBody TrnLimitParamDto dto, Authentication auth) {
        return dbRepo.saveTrnLimitParam(dto, "nou", auth.getName());
    }

    @PutMapping("/trn-limits/{id}")
    @PreAuthorize("hasRole('ADMIN')")
    public ActionResponseDto updateTrnLimit(@PathVariable long id, @RequestBody TrnLimitParamDto dto, Authentication auth) {
        TrnLimitParamDto withId = new TrnLimitParamDto(id, dto.accountClass(), dto.stmtTrnnoLimit(),
                dto.dayInMonth(), dto.stmtFreq(), dto.description(), dto.status(),
                dto.startDate(), dto.endDate(), dto.createdBy(), dto.dateCreated(), dto.modifiedBy(), dto.dateModified());
        return dbRepo.saveTrnLimitParam(withId, "modificare", auth.getName());
    }

    @DeleteMapping("/trn-limits/{id}")
    @PreAuthorize("hasRole('ADMIN')")
    public ActionResponseDto deactivateTrnLimit(@PathVariable long id, Authentication auth) {
        TrnLimitParamDto dto = new TrnLimitParamDto(id, null, null, null, null, null, null, null, null, null, null, null, null);
        return dbRepo.saveTrnLimitParam(dto, "stergere", auth.getName());
    }

    // --- BV_TEMPLATE_DETAILS ---
    @GetMapping("/templates")
    public List<TemplateDetailDto> listTemplates(@RequestParam(required = false) String search) {
        return dbRepo.listTemplateDetails(search);
    }

    @GetMapping("/template-options")
    public List<String> listTemplateOptions() {
        return dbRepo.listTemplateDescriptions();
    }

    @PostMapping("/templates")
    @PreAuthorize("hasRole('ADMIN')")
    public ActionResponseDto createTemplate(@RequestBody TemplateDetailDto dto, Authentication auth) {
        return dbRepo.saveTemplateDetail(dto, "nou", auth.getName());
    }

    @PutMapping("/templates/{id}")
    @PreAuthorize("hasRole('ADMIN')")
    public ActionResponseDto updateTemplate(@PathVariable long id, @RequestBody TemplateDetailDto dto, Authentication auth) {
        TemplateDetailDto withId = new TemplateDetailDto(id, dto.tmpldetTrnCode(), dto.tmpldetTemplateId(),
                dto.templateDescription(), dto.tmpldetStatus(), dto.tmpldetStartDate(), dto.tmpldetEndDate(),
                dto.tmpldetCreatedBy(), dto.tmpldetDateCreated(), dto.tmpldetUpdatedBy(), dto.tmpldetDateUpdated(),
                dto.likeModule(), dto.notLikeModule(), dto.tmplDbCr(), dto.transferType());
        return dbRepo.saveTemplateDetail(withId, "modificare", auth.getName());
    }

    @DeleteMapping("/templates/{id}")
    @PreAuthorize("hasRole('ADMIN')")
    public ActionResponseDto deactivateTemplate(@PathVariable long id,
                                                @RequestParam String trnCode,
                                                @RequestParam String templateDescription,
                                                Authentication auth) {
        TemplateDetailDto dto = new TemplateDetailDto(id, trnCode, null, templateDescription,
                null, null, null, null, null, null, null, null, null, null, null);
        return dbRepo.saveTemplateDetail(dto, "stergere", auth.getName());
    }

    // --- BV_FEES_ACCOUNT_CLASSES ---
    @GetMapping("/fee-classes")
    public List<FeeAccountClassDto> listFeeClasses(@RequestParam(required = false) String search) {
        return dbRepo.listFeeAccountClasses(search);
    }

    @PostMapping("/fee-classes")
    @PreAuthorize("hasRole('ADMIN')")
    public ActionResponseDto createFeeClass(@RequestBody FeeAccountClassDto dto, Authentication auth) {
        return dbRepo.saveFeeAccountClass(dto, "nou", auth.getName());
    }

    @PutMapping("/fee-classes/{id}")
    @PreAuthorize("hasRole('ADMIN')")
    public ActionResponseDto updateFeeClass(@PathVariable long id, @RequestBody FeeAccountClassDto dto, Authentication auth) {
        FeeAccountClassDto withId = new FeeAccountClassDto(id, dto.accountClass(), dto.description(),
                dto.status(), dto.startDate(), dto.endDate(), dto.createdBy(), dto.dateCreated(),
                dto.modifiedBy(), dto.dateModified());
        return dbRepo.saveFeeAccountClass(withId, "modificare", auth.getName());
    }

    @DeleteMapping("/fee-classes/{id}")
    @PreAuthorize("hasRole('ADMIN')")
    public ActionResponseDto deactivateFeeClass(@PathVariable long id,
                                                @RequestParam String accountClass,
                                                @RequestParam String description,
                                                Authentication auth) {
        FeeAccountClassDto dto = new FeeAccountClassDto(id, accountClass, description, null, null, null, null, null, null, null);
        return dbRepo.saveFeeAccountClass(dto, "stergere", auth.getName());
    }

    // --- BV_CHARGE_EXCEPTIONS ---
    @GetMapping("/charge-exceptions")
    public List<ChargeExceptionDto> listChargeExceptions(@RequestParam(required = false) String search) {
        return dbRepo.listChargeExceptions(search);
    }

    @PostMapping("/charge-exceptions")
    @PreAuthorize("hasRole('ADMIN')")
    public ActionResponseDto createChargeException(@RequestBody ChargeExceptionDto dto, Authentication auth) {
        return dbRepo.saveChargeException(dto, "nou", auth.getName());
    }

    @PutMapping("/charge-exceptions/{accountClass}")
    @PreAuthorize("hasRole('ADMIN')")
    public ActionResponseDto updateChargeException(@PathVariable String accountClass,
                                                   @RequestBody ChargeExceptionDto dto,
                                                   Authentication auth) {
        ChargeExceptionDto withKey = new ChargeExceptionDto(accountClass, dto.description(), dto.acClassType(),
                dto.createdBy(), dto.dateCreated());
        return dbRepo.saveChargeException(withKey, "modificare", auth.getName());
    }

    @DeleteMapping("/charge-exceptions/{accountClass}")
    @PreAuthorize("hasRole('ADMIN')")
    public ActionResponseDto deleteChargeException(@PathVariable String accountClass,
                                                   @RequestParam String description,
                                                   @RequestParam String acClassType,
                                                   Authentication auth) {
        ChargeExceptionDto dto = new ChargeExceptionDto(accountClass, description, acClassType, null, null);
        return dbRepo.saveChargeException(dto, "stergere", auth.getName());
    }
}
