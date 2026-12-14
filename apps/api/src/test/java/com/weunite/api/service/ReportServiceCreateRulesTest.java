package com.weunite.api.service;

import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

import com.weunite.api.common.exception.BusinessRuleException;
import com.weunite.api.common.exception.DuplicateResourceException;
import com.weunite.api.opportunities.domain.Opportunity;
import com.weunite.api.opportunities.exception.OpportunityNotFoundException;
import com.weunite.api.opportunities.repository.OpportunityRepository;
import com.weunite.api.posts.domain.Comment;
import com.weunite.api.posts.domain.Post;
import com.weunite.api.posts.exception.CommentNotFoundException;
import com.weunite.api.posts.exception.PostNotFoundException;
import com.weunite.api.posts.repository.CommentRepository;
import com.weunite.api.posts.repository.PostRepository;
import com.weunite.api.reports.domain.Report;
import com.weunite.api.reports.domain.ReportTarget;
import com.weunite.api.reports.dto.ReportRequestDTO;
import com.weunite.api.reports.mapper.ReportMapper;
import com.weunite.api.reports.repository.ReportRepository;
import com.weunite.api.reports.service.ReportService;
import com.weunite.api.users.domain.Company;
import com.weunite.api.users.domain.User;
import com.weunite.api.users.repository.UserRepository;
import java.util.Optional;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.InjectMocks;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;

@ExtendWith(MockitoExtension.class)
class ReportServiceCreateRulesTest {

  private static final Long REPORTER_ID = 1L;
  private static final Long OWNER_ID = 2L;

  @Mock private ReportRepository reportRepository;
  @Mock private UserRepository userRepository;
  @Mock private ReportMapper reportMapper;
  @Mock private PostRepository postRepository;
  @Mock private CommentRepository commentRepository;
  @Mock private OpportunityRepository opportunityRepository;

  @InjectMocks private ReportService reportService;

  private User user(Long id) {
    User user = mock(User.class);
    when(user.getId()).thenReturn(id);
    return user;
  }

  private void reporterExists() {
    when(userRepository.findById(REPORTER_ID)).thenReturn(Optional.of(mock(User.class)));
  }

  @Test
  @DisplayName("Should answer 404 when the reported post does not exist or was deleted")
  void missingPost() {
    reporterExists();
    when(postRepository.findByIdAndDeletedFalse(9L)).thenReturn(Optional.empty());

    assertThrows(
        PostNotFoundException.class,
        () -> reportService.createReport(REPORTER_ID, new ReportRequestDTO("POST", 9L, "x")));
    verify(reportRepository, never()).save(any());
  }

  @Test
  @DisplayName("Should answer 404 when the reported comment does not exist or was deleted")
  void missingComment() {
    reporterExists();
    when(commentRepository.findByIdAndDeletedFalse(9L)).thenReturn(Optional.empty());

    assertThrows(
        CommentNotFoundException.class,
        () -> reportService.createReport(REPORTER_ID, new ReportRequestDTO("comment", 9L, "x")));
    verify(reportRepository, never()).save(any());
  }

  @Test
  @DisplayName("Should answer 404 when the reported opportunity does not exist or was deleted")
  void missingOpportunity() {
    reporterExists();
    when(opportunityRepository.findByIdAndDeletedFalse(9L)).thenReturn(Optional.empty());

    assertThrows(
        OpportunityNotFoundException.class,
        () ->
            reportService.createReport(REPORTER_ID, new ReportRequestDTO("OPPORTUNITY", 9L, "x")));
  }

  @Test
  @DisplayName("Should reject reporting your own post")
  void ownPost() {
    reporterExists();
    Post post = mock(Post.class);
    User author = user(REPORTER_ID);
    when(post.getUser()).thenReturn(author);
    when(postRepository.findByIdAndDeletedFalse(9L)).thenReturn(Optional.of(post));

    assertThrows(
        BusinessRuleException.class,
        () -> reportService.createReport(REPORTER_ID, new ReportRequestDTO("POST", 9L, "x")));
    verify(reportRepository, never()).save(any());
  }

  @Test
  @DisplayName("Should reject reporting your own comment")
  void ownComment() {
    reporterExists();
    Comment comment = mock(Comment.class);
    User author = user(REPORTER_ID);
    when(comment.getUser()).thenReturn(author);
    when(commentRepository.findByIdAndDeletedFalse(9L)).thenReturn(Optional.of(comment));

    assertThrows(
        BusinessRuleException.class,
        () -> reportService.createReport(REPORTER_ID, new ReportRequestDTO("COMMENT", 9L, "x")));
  }

  @Test
  @DisplayName("Should reject reporting your own opportunity")
  void ownOpportunity() {
    reporterExists();
    Opportunity opportunity = mock(Opportunity.class);
    Company company = mock(Company.class);
    when(company.getId()).thenReturn(REPORTER_ID);
    when(opportunity.getCompany()).thenReturn(company);
    when(opportunityRepository.findByIdAndDeletedFalse(9L)).thenReturn(Optional.of(opportunity));

    assertThrows(
        BusinessRuleException.class,
        () ->
            reportService.createReport(REPORTER_ID, new ReportRequestDTO("OPPORTUNITY", 9L, "x")));
  }

  @Test
  @DisplayName("Should answer 409 when the same user already reported the same entity")
  void duplicateReport() {
    reporterExists();
    Post post = mock(Post.class);
    User author = user(OWNER_ID);
    when(post.getUser()).thenReturn(author);
    when(postRepository.findByIdAndDeletedFalse(9L)).thenReturn(Optional.of(post));
    when(reportRepository.existsByReporterIdAndTarget(
            REPORTER_ID, new ReportTarget(Report.ReportType.POST, 9L)))
        .thenReturn(true);

    assertThrows(
        DuplicateResourceException.class,
        () -> reportService.createReport(REPORTER_ID, new ReportRequestDTO("POST", 9L, "x")));
    verify(reportRepository, never()).save(any());
  }

  @Test
  @DisplayName("Should save the report when it is valid, from another user and not duplicated")
  void validReport() {
    reporterExists();
    Post post = mock(Post.class);
    User author = user(OWNER_ID);
    when(post.getUser()).thenReturn(author);
    when(postRepository.findByIdAndDeletedFalse(9L)).thenReturn(Optional.of(post));

    reportService.createReport(REPORTER_ID, new ReportRequestDTO("POST", 9L, "x"));

    verify(reportRepository).save(any(Report.class));
  }
}
