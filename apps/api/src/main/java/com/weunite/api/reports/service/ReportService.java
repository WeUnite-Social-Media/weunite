package com.weunite.api.reports.service;

import com.weunite.api.common.exception.BusinessRuleException;
import com.weunite.api.common.exception.DuplicateResourceException;
import com.weunite.api.common.response.ResponseDTO;
import com.weunite.api.opportunities.exception.OpportunityNotFoundException;
import com.weunite.api.opportunities.repository.OpportunityRepository;
import com.weunite.api.posts.exception.CommentNotFoundException;
import com.weunite.api.posts.exception.PostNotFoundException;
import com.weunite.api.posts.repository.CommentRepository;
import com.weunite.api.posts.repository.PostRepository;
import com.weunite.api.reports.domain.Report;
import com.weunite.api.reports.domain.ReportTarget;
import com.weunite.api.reports.dto.ReportDTO;
import com.weunite.api.reports.dto.ReportRequestDTO;
import com.weunite.api.reports.mapper.ReportMapper;
import com.weunite.api.reports.repository.ReportRepository;
import com.weunite.api.users.domain.User;
import com.weunite.api.users.exception.UserNotFoundException;
import com.weunite.api.users.repository.UserRepository;
import java.util.List;
import java.util.Locale;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

@Service
public class ReportService {

  private final ReportRepository reportRepository;
  private final UserRepository userRepository;
  private final ReportMapper reportMapper;
  private final PostRepository postRepository;
  private final CommentRepository commentRepository;
  private final OpportunityRepository opportunityRepository;

  public ReportService(
      ReportRepository reportRepository,
      UserRepository userRepository,
      ReportMapper reportMapper,
      PostRepository postRepository,
      CommentRepository commentRepository,
      OpportunityRepository opportunityRepository) {
    this.reportRepository = reportRepository;
    this.userRepository = userRepository;
    this.reportMapper = reportMapper;
    this.postRepository = postRepository;
    this.commentRepository = commentRepository;
    this.opportunityRepository = opportunityRepository;
  }

  @Transactional
  public ResponseDTO<ReportDTO> createReport(Long userId, ReportRequestDTO reportRequestDTO) {
    User user = userRepository.findById(userId).orElseThrow(UserNotFoundException::new);

    Report.ReportType type = Report.ReportType.valueOf(reportRequestDTO.type().toUpperCase());

    Long entityId = reportRequestDTO.entityId();

    // 404 when the target is missing or deleted; 400 when it belongs to the reporter.
    Long ownerId = findActiveEntityOwnerId(type, entityId);
    if (userId.equals(ownerId)) {
      throw new BusinessRuleException("Voce nao pode denunciar o seu proprio conteudo.");
    }

    if (reportRepository.existsByReporterIdAndTarget(userId, new ReportTarget(type, entityId))) {
      throw new DuplicateResourceException("Voce ja denunciou este conteudo.");
    }

    Report report = new Report(user, type, entityId, reportRequestDTO.reason());

    reportRepository.save(report);

    return reportMapper.toResponseDTO("Denúncia registrada com sucesso!", report);
  }

  private Long findActiveEntityOwnerId(Report.ReportType type, Long entityId) {
    return switch (type) {
      case POST ->
          postRepository
              .findByIdAndDeletedFalse(entityId)
              .orElseThrow(PostNotFoundException::new)
              .getUser()
              .getId();
      case COMMENT ->
          commentRepository
              .findByIdAndDeletedFalse(entityId)
              .orElseThrow(CommentNotFoundException::new)
              .getUser()
              .getId();
      case OPPORTUNITY ->
          opportunityRepository
              .findByIdAndDeletedFalse(entityId)
              .orElseThrow(OpportunityNotFoundException::new)
              .getCompany()
              .getId();
    };
  }

  @Transactional(readOnly = true)
  public List<ReportDTO> getAllPendingReports() {
    List<Report> reports = reportRepository.findAllPendingReports();
    return reportMapper.toReportDTOList(reports);
  }

  @Transactional(readOnly = true)
  public List<ReportDTO> getAllReports() {
    return reportMapper.toReportDTOList(reportRepository.findAllReports());
  }

  @Transactional(readOnly = true)
  public List<ReportDTO> getAllReportsByStatus(String status) {
    Report.ReportStatus reportStatus = Report.ReportStatus.valueOf(status.toUpperCase(Locale.ROOT));
    return reportMapper.toReportDTOList(reportRepository.findAllReportsByStatus(reportStatus));
  }

  @Transactional(readOnly = true)
  public Long getReportCount(Long entityId, String type) {
    Report.ReportType reportType = Report.ReportType.valueOf(type.toUpperCase(Locale.ROOT));
    return reportRepository.countByTargetAndStatus(
        new ReportTarget(reportType, entityId), Report.ReportStatus.PENDING);
  }
}
