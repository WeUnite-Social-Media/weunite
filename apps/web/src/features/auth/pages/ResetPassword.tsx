import { Button } from "@/shared/components/ui/button";
import {
  Card,
  CardContent,
  CardDescription,
  CardHeader,
  CardTitle,
} from "@/shared/components/ui/card";
import {
  Form,
  FormControl,
  FormField,
  FormItem,
  FormLabel,
  FormMessage,
} from "@/shared/components/ui/form";
import { Input } from "@/shared/components/ui/input";
import { Progress } from "@/shared/components/ui/progress";
import { useAuthMessages } from "@/features/auth/hooks/useAuthMessages";
import { usePasswordStrength } from "@/features/auth/hooks/usePasswordStrength";
import {
  clearPasswordResetSession,
  resolvePasswordResetSession,
} from "@/features/auth/lib/passwordResetSession";
import { resetPasswordSchema } from "@/features/auth/schemas/recovery.schema";
import { useAuthStore } from "@/features/auth/stores/useAuthStore";
import { zodResolver } from "@hookform/resolvers/zod";
import { ArrowLeft, Eye, EyeOff, KeyRound, Loader2 } from "lucide-react";
import { useEffect, useState } from "react";
import { useForm } from "react-hook-form";
import { useLocation, useNavigate } from "react-router-dom";
import { toast } from "sonner";
import type { z } from "zod";

export function ResetPassword() {
  const form = useForm<z.infer<typeof resetPasswordSchema>>({
    resolver: zodResolver(resetPasswordSchema),
    defaultValues: {
      newPassword: "",
      newPasswordConfirmation: "",
    },
  });
  const [showNewPassword, setShowNewPassword] = useState(false);
  const [showNewPasswordConfirmation, setShowNewPasswordConfirmation] =
    useState(false);
  const { resetPassword } = useAuthStore();
  const location = useLocation();
  const navigate = useNavigate();
  // E-mail and code come from the router state, or from sessionStorage after a refresh.
  const [resetSession] = useState(() =>
    resolvePasswordResetSession(location.state),
  );
  const password = form.watch("newPassword");
  const progress = usePasswordStrength(password);

  async function onSubmit(values: z.infer<typeof resetPasswordSchema>) {
    if (resetSession) {
      await resetPassword(
        { newPassword: values.newPassword },
        resetSession.email,
        resetSession.code,
      );
      clearPasswordResetSession();
      navigate("/auth");
    } else {
      navigate("/auth/send-reset-password", { replace: true });
    }
  }

  // Opened without the data of a reset in progress (direct access, old link): start over.
  useEffect(() => {
    if (!resetSession) {
      toast.error("Solicite um novo código para redefinir a senha", {
        position: "top-center",
      });
      navigate("/auth/send-reset-password", { replace: true });
    }
  }, [navigate, resetSession]);

  const leave = () => {
    clearPasswordResetSession();
    navigate("/auth");
  };

  useAuthMessages();

  if (!resetSession) {
    return null;
  }

  return (
    <div className="flex items-center justify-center min-h-screen p-4">
      <Card className="w-[380px]">
        <CardHeader>
          <button
            type="button"
            className="flex items-center gap-1 text-sm text-muted-foreground hover:text-foreground cursor-pointer transition-colors"
            onClick={leave}
          >
            <ArrowLeft size={16} /> Voltar
          </button>
          <div className="flex flex-col text-center space-y-2">
            <CardTitle className="text-2xl font-bold">
              Redefinição de senha
            </CardTitle>
            <CardDescription className="text-muted-foreground">
              Insira sua nova senha
            </CardDescription>
          </div>
        </CardHeader>
        <CardContent className="pt-4">
          <Form {...form}>
            <form onSubmit={form.handleSubmit(onSubmit)} className="space-y-6">
              <FormField
                control={form.control}
                name="newPassword"
                render={({ field }) => (
                  <FormItem className="w-full">
                    <FormLabel>Nova senha</FormLabel>
                    <div className="relative">
                      <KeyRound
                        className="absolute left-3 top-2.5 h-4 w-4 text-muted-foreground"
                        aria-hidden="true"
                      />
                      <FormControl>
                        <Input
                          type={showNewPassword ? "text" : "password"}
                          placeholder="**********"
                          className="pl-8"
                          {...field}
                        />
                      </FormControl>
                      <button
                        type="button"
                        onClick={() => setShowNewPassword(!showNewPassword)}
                        aria-label={
                          showNewPassword
                            ? "Ocultar nova senha"
                            : "Mostrar nova senha"
                        }
                        aria-pressed={showNewPassword}
                        className="absolute right-3 top-2.5 transition-transform duration-300 ease-in-out"
                      >
                        {showNewPassword ? (
                          <EyeOff className="h-4 w-4 text-muted-foreground animate-pulse" />
                        ) : (
                          <Eye className="h-4 w-4 text-muted-foreground animate-pulse" />
                        )}
                      </button>
                    </div>
                    <FormMessage className="text-xs" />
                  </FormItem>
                )}
              />
              <FormField
                control={form.control}
                name="newPasswordConfirmation"
                render={({ field }) => (
                  <FormItem className="w-full">
                    <FormLabel>Confirme sua nova senha</FormLabel>
                    <div className="relative">
                      <KeyRound
                        className="absolute left-3 top-2.5 h-4 w-4 text-muted-foreground"
                        aria-hidden="true"
                      />
                      <FormControl>
                        <Input
                          type={
                            showNewPasswordConfirmation ? "text" : "password"
                          }
                          placeholder="**********"
                          className="pl-8"
                          {...field}
                        />
                      </FormControl>
                      <button
                        type="button"
                        onClick={() =>
                          setShowNewPasswordConfirmation(
                            !showNewPasswordConfirmation,
                          )
                        }
                        aria-label={
                          showNewPasswordConfirmation
                            ? "Ocultar confirmação de senha"
                            : "Mostrar confirmação de senha"
                        }
                        aria-pressed={showNewPasswordConfirmation}
                        className="absolute right-3 top-2.5 transition-transform duration-300 ease-in-out"
                      >
                        {showNewPasswordConfirmation ? (
                          <EyeOff className="h-4 w-4 text-muted-foreground animate-pulse" />
                        ) : (
                          <Eye className="h-4 w-4 text-muted-foreground animate-pulse" />
                        )}
                      </button>
                    </div>
                    <FormMessage className="text-xs" />
                  </FormItem>
                )}
              />
              <div>
                <Progress value={progress} aria-label="Segurança da senha" />
                <span className="text-xs">Segurança da senha</span>
              </div>

              <Button
                className="w-full"
                type="submit"
                disabled={
                  form.formState.isSubmitting || !form.formState.isDirty
                }
              >
                {form.formState.isSubmitting ? (
                  <>
                    <Loader2 className="animate-spin" aria-hidden="true" />
                    <span className="sr-only">Redefinindo...</span>
                  </>
                ) : (
                  "Redefinir"
                )}
              </Button>
            </form>
          </Form>
        </CardContent>
      </Card>
    </div>
  );
}
